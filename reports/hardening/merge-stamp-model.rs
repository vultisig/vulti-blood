//! The mixed-fleet model of reports/handoff/cloud/mcp-hang.md 2a. Copy to crates/vulti-core/tests/ of vultisig/vulti 3f6bfc1,
//! then: cargo test -p vulti-core --test merge-stamp-model -- --nocapture (about two minutes).
//! Scratch: three devices with this merge; some stamp a save after a merge against the version before it (released), some against the merge (fixed).
use sha2::{Digest, Sha256};
use std::collections::{BTreeMap, BTreeSet};
use vulti_core::{merge, vault::Entry};
struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 { self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15); let mut z = self.0; z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9); z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB); z ^ (z >> 31) }
    fn below(&mut self, n: u64) -> u64 { self.next() % n }
}
#[derive(Clone)]
struct Dev { fixed: u8, log: BTreeMap<String, Entry>, retired: BTreeSet<String>, cached: Option<Entry>, before: Option<Entry> }
impl Dev {
    fn seal(&mut self, salt: u64, e: Entry) { let e = merge::compact(e); let id = hex::encode(Sha256::digest(format!("{salt}{}", serde_json::to_string(&e).unwrap()))); self.log.insert(id, e); }
    fn newest(&self) -> (&String, &Entry) { self.log.iter().max_by_key(|(r, e)| (e.updated_at, *r)).unwrap() }
    fn reconcile(&mut self, salt: u64) {
        let (r, n) = { let (r, n) = self.newest(); (r.clone(), n.clone()) };
        self.cached = Some(n.clone()); self.before = Some(n.clone());
        let others: Vec<Entry> = self.log.iter().filter(|(k, _)| **k != r).map(|(_, e)| e.clone()).collect();
        if others.is_empty() { return }
        let mut gone: Vec<String> = self.log.keys().filter(|k| **k != r).cloned().collect();
        if let Some(m) = merge::merge_versions(&n, &others) {
            let m = Entry { updated_at: merge::after(n.updated_at), ..m };
            gone.push(r); self.cached = Some(m.clone());
            for g in &gone { self.log.remove(g); } self.seal(salt, m);
        }
        for g in gone { self.log.remove(&g); self.retired.insert(g); }
    }
    fn take(&mut self, o: &Dev) { for r in &o.retired { self.log.remove(r); self.retired.insert(r.clone()); } for (r, e) in &o.log { if !self.retired.contains(r) { self.log.insert(r.clone(), e.clone()); } } }
}
/// For each field: is the value at the end the one set last?
/// `how`: bit 0 the password's times are true, 1 the notes', 2 the label's.
fn run(seed: u64, fixed: usize, how: u8, tell: bool) -> [bool; 3] {
    let mut r = Rng(seed); let first = r.below(3) as usize;
    let mut d: Vec<Dev> = (0..3).map(|i| Dev { fixed: if (i + first) % 3 < fixed { how } else { 0 }, log: BTreeMap::new(), retired: BTreeSet::new(), cached: None, before: None }).collect();
    let base = Entry { id: "a".into(), host: "b.com".into(), created_at: 1, updated_at: 1, ..Entry::default() };
    d[0].seal(0, base.clone()); let l = d[0].log.clone(); for x in &mut d { x.log = l.clone(); x.reconcile(0); }
    let mut last = [String::new(), String::new(), String::new()]; let mut t = 10;
    for step in 0..14 { t += 1 + 3 * r.below(4); let (i, k) = (r.below(3) as usize, r.below(3) as usize); let salt = r.next();
        if r.below(100) < 50 { if i != k { if tell { println!("  {t}: {i} and {k} sync"); } let (a, b) = (d[i].clone(), d[k].clone()); d[i].take(&b); d[k].take(&a); d[i].reconcile(salt); d[k].reconcile(salt + 1); } }
        else { let shown = d[i].newest().1.clone(); let mut e = Entry { updated_at: t.max(shown.updated_at + 1), ..shown.clone() }; let v = format!("v{step}"); let f = r.below(3) as usize;
            match f { 0 => e.password = v.clone(), 1 => e.notes = v.clone(), _ => e.label = v.clone() } last[f] = v;
            e.carry_password_history(&shown, t); let (new, old) = (merge::stamped(&e, d[i].cached.as_ref()), merge::stamped(&e, d[i].before.as_ref())); let mut e = old;
            for (b, f) in ["password", "notes", "label"].iter().enumerate() { if d[i].fixed & 1 << b != 0 { e.stamps.insert(f.to_string(), new.stamps[*f]); } }
            if tell { println!("  {t}: device {i}{} sets {}; its version says password {:?} set at {}, notes {:?} at {}, label {:?} at {}", if d[i].fixed > 0 { " (updated)" } else { "" }, ["password", "notes", "label"][f], e.password, merge::stamp(&e, "password"), e.notes, merge::stamp(&e, "notes"), e.label, merge::stamp(&e, "label")); }
            d[i].seal(salt, e); d[i].reconcile(salt + 1); } }
    for _ in 0..4 { for (a, b) in [(0, 1), (1, 2), (0, 2)] { let (x, y) = (d[a].clone(), d[b].clone()); d[a].take(&y); d[b].take(&x); d[a].reconcile(1); d[b].reconcile(1); } }
    let e = d[0].newest().1; if tell { println!("  end: password {:?}, notes {:?}, label {:?}; last set {:?}; past {:?}", e.password, e.notes, e.label, last, e.password_history.iter().map(|p| &p.password).collect::<Vec<_>>()); } assert_eq!(merge::normal(e), merge::normal(d[2].newest().1)); [e.password == last[0], e.notes == last[1], e.label == last[2]]
}
#[test] fn mixed() {
    let n = 60_000u64; let base: Vec<_> = (0..n).map(|s| run(s, 0, 7, false)).collect();
    std::thread::scope(|sc| { for (name, how) in [("all fields", 7u8), ("password only", 1)] { let base = &base; sc.spawn(move || {
        let mut shown = false;
        for f in 1..4 { let (mut wrong, mut mend, mut worse) = ([0; 3], [0; 3], [0; 3]);
            for s in 0..n { let x = run(s, f, how, false); let o = base[s as usize];
                for k in 0..3 { wrong[k] += !x[k] as usize; mend[k] += (!o[k] && x[k]) as usize; worse[k] += (o[k] && !x[k]) as usize; }
                if how == 7 && f == 1 && !shown && (0..3).any(|k| o[k] && !x[k]) { shown = true; println!("DIAG example, seed {s}, before"); run(s, 0, 7, true); println!("DIAG the same, one updated"); run(s, 1, 7, true); } }
            println!("DIAG {name}, {f} updated: [password, notes, label] wrong {wrong:?} mended {mend:?} newly wrong {worse:?}"); } }); } });
    let mut w = [0; 3]; for o in &base { for k in 0..3 { w[k] += !o[k] as usize } } println!("DIAG none updated: wrong {w:?}");
}
