//! Compiled as a child of the reference's hidden/read.rs (build.rs), so
//! that it calls the private stages themselves. Not Vulti's.

use super::*;
use std::cell::RefCell;

/// What a stage operation is waiting for, and what it got.
#[derive(Default)]
struct Tap {
    lags: bool,
    soft: bool,
    got_lags: Option<Lags>,
    got_soft: Option<(V, Vec<f32>)>,
}

/// rmin, rmax, tau, the peaks (height, x, y), and the array.
pub struct Lags {
    pub limits: [f32; 3],
    pub peaks: Vec<[f32; 3]>,
    pub side: usize,
    pub hp: Vec<f32>,
}

/// z, u, v, d.
pub type Round = (f32, V, V, V);

/// A budget no stage here comes near: `Start` bounds the work.
const PLENTY: u64 = 1 << 62;

thread_local! {
    static TAP: RefCell<Tap> = RefCell::new(Tap::default());
}

pub(super) fn lags(hp: &Gray, rmin: f32, rmax: f32, tau: f32, peaks: &[(f32, V)]) -> bool {
    TAP.with(|t| {
        let mut t = t.borrow_mut();
        if t.lags {
            t.got_lags = Some(Lags {
                limits: [rmin, rmax, tau],
                peaks: peaks.iter().map(|(v, p)| [*v, p[0], p[1]]).collect(),
                side: hp.w,
                hp: hp.px.clone(),
            });
        }
        t.lags
    })
}

pub(super) fn soft(off: V, l: &[f32]) -> bool {
    TAP.with(|t| {
        let mut t = t.borrow_mut();
        if t.soft {
            t.got_soft = Some((off, l.to_vec()));
        }
        t.soft
    })
}

fn tapped(want: impl Fn(&mut Tap), f: impl FnOnce()) -> Tap {
    TAP.with(|t| {
        *t.borrow_mut() = Tap::default();
        want(&mut t.borrow_mut());
    });
    f();
    TAP.with(|t| std::mem::take(&mut *t.borrow_mut()))
}

pub fn autocorr(g: &Gray, n: usize) -> Option<Lags> {
    tapped(|t| t.lags = true, || drop(find_lattice(g, n))).got_lags
}

fn flat(l: Lattice) -> [f32; 4] {
    [l.a[0], l.a[1], l.b[0], l.b[1]]
}

pub fn all_lattices(y: &Gray, n: usize) -> Vec<[f32; 4]> {
    lattices(y, n).into_iter().map(flat).collect()
}

/// `None`: no lattice of the tile's, or more work than one read may do.
pub fn orient(y: &Gray, n: usize, l: [f32; 4]) -> Option<(f32, Vec<Round>)> {
    let lat = Lattice { a: [l[0], l[1]], b: [l[2], l[3]] };
    let cp = cell_of(&lat, y, n).filter(|cp| *cp <= 64.0)?;
    let res = super::residue(y, cp, &mut Budget(PLENTY))?;
    let ways = orientations(&res, &Layout::new(n), &lat, &mut Budget(WORK_LIMIT))?;
    Some((cp, ways.iter().map(|w| (w.z, w.u, w.v, w.d)).collect()))
}

/// o, u, v.
fn affine(a: [f32; 6]) -> Map {
    Map::Affine { o: [a[0], a[1]], u: [a[2], a[3]], v: [a[4], a[5]] }
}

pub fn range(a: [f32; 6], w: usize, h: usize, pad: i64) -> [i64; 4] {
    let r = range_of([a[0], a[1]], [a[2], a[3]], [a[4], a[5]], w, h, pad);
    [r.u0, r.u1, r.v0, r.v1]
}

fn of(r: [i64; 4]) -> Range {
    Range { u0: r[0], u1: r[1], v0: r[2], v1: r[3] }
}

/// The weights as u0, v0, step, cols, rows and the list.
pub type Trust = ([i64; 5], Vec<f32>);

fn numbers(h: &Homog) -> [f64; 14] {
    let mut x = [0.0; 14];
    x[..8].copy_from_slice(&h.h);
    x[8..].copy_from_slice(&[h.cu, h.cv, h.su, h.cx, h.cy, h.sx]);
    x
}

fn homog_of(x: [f64; 14]) -> Homog {
    Homog {
        h: x[..8].try_into().unwrap(),
        cu: x[8],
        cv: x[9],
        su: x[10],
        cx: x[11],
        cy: x[12],
        sx: x[13],
    }
}

/// Where a stage starts: the image as read, the cell, and the affine map.
pub struct Start {
    res: Marked,
    layout: Layout,
    map: Map,
    r: Range,
    cp: f32,
}

impl Start {
    pub fn new(y: &Gray, n: usize, at: [f32; 6], cp: f32) -> Start {
        Start {
            res: super::residue(y, cp, &mut Budget(PLENTY)).expect("plenty"),
            layout: Layout::new(n),
            map: affine(at),
            r: of(range(at, y.w, y.h, 2)),
            cp,
        }
    }

    fn grown(&self, t: i64) -> Option<(Map, Weights)> {
        grow(&self.res, &self.map, self.r, &self.layout, self.cp, t, &mut Budget(PLENTY)).expect("plenty")
    }

    pub fn grow(&self, t: i64) -> Option<([f64; 14], Trust)> {
        let (m, w) = self.grown(t)?;
        let Map::Homog(h) = m else { unreachable!("grow fits a homography") };
        Some((numbers(&h), ([w.u0, w.v0, w.step, w.cols, w.rows], w.w)))
    }

    /// The map and the weights for `t` (0: the start itself).
    fn map(&self, t: i64, weighted: bool) -> Option<(Map, Option<Weights>)> {
        if t == 0 {
            return Some((self.map.clone(), None));
        }
        let (m, w) = self.grown(t)?;
        Some((m, weighted.then_some(w)))
    }

    /// `None`: no map. The offset and the soft bits.
    pub fn soft(&self, t: i64, weighted: bool) -> Option<(V, Vec<f32>)> {
        let (m, w) = self.map(t, weighted)?;
        let run = || drop(decode(&self.res, &m, self.r, &self.layout, self.cp, w.as_ref(), &mut Budget(PLENTY)));
        tapped(|t| t.soft = true, run).got_soft
    }

    /// `None`: no map. `Some(None)`: no key there.
    pub fn decode(&self, t: i64, weighted: bool) -> Option<Option<Reading>> {
        let (m, w) = self.map(t, weighted)?;
        decode(&self.res, &m, self.r, &self.layout, self.cp, w.as_ref(), &mut Budget(PLENTY))
    }
}

/// An affine map or a homography.
pub enum Warp {
    Affine([f32; 6]),
    Homog([f64; 14]),
}

impl Warp {
    fn map(&self) -> Map {
        match self {
            Warp::Affine(a) => affine(*a),
            Warp::Homog(h) => Map::Homog(homog_of(*h)),
        }
    }

    pub fn at(&self, u: f32, v: f32) -> V {
        self.map().at(u, v)
    }
}

pub fn folded(res: &Gray, m: &Warp, r: [i64; 4], n: usize, off: V, w: Option<Trust>) -> Vec<f32> {
    let w = w.map(|(k, w)| Weights { u0: k[0], v0: k[1], step: k[2], cols: k[3], rows: k[4], w });
    fold_at(res, &m.map(), of(r), n, off, w.as_ref()).to_vec()
}

pub fn located(f: &[f32], pilot: &[f32], n: usize, window: Option<i64>) -> Option<(V, f32)> {
    locate(f, pilot, n, window)
}

pub fn equalized(f: &[f32], pilot: &[f32], n: usize) -> Vec<f32> {
    equalize(f, pilot, n).to_vec()
}

/// `Homog::fit`, and the map at each probe.
pub fn fitted(pts: &[(V, V, f32)], tol: f32, probes: &[V]) -> Option<([f64; 14], Vec<V>)> {
    let h = Homog::fit(pts, tol)?;
    Some((numbers(&h), probes.iter().map(|p| h.at(p[0], p[1])).collect()))
}
