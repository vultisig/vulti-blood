//! The operations on Vulti's own code, framed as seam/code_import.h says.

use crate::{Case, Seam};
use vb_kit::{Frame, Out, Reader};
use vulti_core::code_import::{parse_export, parse_migration, plan, Codes, Placement, SkipReason};
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::Entry;
use vulti_core::Error;

pub struct Reference;

impl Seam for Reference {
    fn call(&self, case: &Case) -> Out {
        let r = match case {
            Case::Migration(uri) => migration(uri),
            Case::Export(data) => Some(export(data)),
            Case::Plan(e, r, c) => place(e, r, c),
        };
        r.map_or(Out::None, Out::Bytes)
    }
}

pub fn migration(uri: &[u8]) -> Option<Vec<u8>> {
    let uri = std::str::from_utf8(uri).ok()?;
    Some(codes_frame(parse_migration(uri)))
}

pub fn export(data: &[u8]) -> Vec<u8> {
    codes_frame(parse_export(data))
}

fn codes_frame(r: Result<Codes, Error>) -> Vec<u8> {
    let mut f = Frame::new();
    match r {
        Err(Error::NotCodeExport) => {
            f.u8(1);
        }
        Err(Error::EncryptedCodeExport) => {
            f.u8(2);
        }
        Err(Error::FileTooLarge) => {
            f.u8(3);
        }
        Err(e) => panic!("an error the seam does not know: {e:?}"),
        Ok(c) => {
            f.u8(0)
                .u32(c.batch_index)
                .u32(c.batch_size)
                .u32(c.batch_id)
                .u32(c.missing_parts);
            put_totps(&mut f, &c.codes);
            f.count(c.skipped.len() as u32);
            for s in &c.skipped {
                f.str(&s.issuer).str(&s.account).u8(match s.reason {
                    SkipReason::Counter => 0,
                    SkipReason::OtherKind => 1,
                    SkipReason::Unreadable => 2,
                });
            }
        }
    }
    f.into_vec()
}

pub fn put_totps(f: &mut Frame, codes: &[Totp]) {
    f.count(codes.len() as u32);
    for t in codes {
        f.str(&t.secret).str(&t.issuer).str(&t.account);
        f.u8(t.digits).u32(t.period);
        f.u8(match t.algorithm {
            Algorithm::Sha1 => 0,
            Algorithm::Sha256 => 1,
            Algorithm::Sha512 => 2,
        });
        f.u8(t.piece).u8(t.alone as u8).u8(t.fixed as u8);
    }
}

fn flag(r: &mut Reader) -> Option<bool> {
    r.u8().filter(|b| *b < 2).map(|b| b == 1)
}

pub fn read_totps(src: &[u8]) -> Option<Vec<Totp>> {
    let mut r = Reader::new(src);
    let mut out = Vec::new();
    for _ in 0..r.count()? {
        out.push(Totp {
            secret: r.str()?.into(),
            issuer: r.str()?.into(),
            account: r.str()?.into(),
            digits: r.u8()?,
            period: r.u32()?,
            algorithm: match r.u8()? {
                0 => Algorithm::Sha1,
                1 => Algorithm::Sha256,
                2 => Algorithm::Sha512,
                _ => return None,
            },
            piece: r.u8()?,
            alone: flag(&mut r)?,
            fixed: flag(&mut r)?,
        });
    }
    r.finished().then_some(out)
}

/// How many roots a list holds. Their values are for the Blood side only:
/// the Rust `plan` works them out itself.
fn read_roots(r: &mut Reader) -> Option<usize> {
    let n = r.count()?;
    for _ in 0..n {
        if flag(r)? {
            r.str()?;
        }
    }
    Some(n as usize)
}

pub fn place(entries: &[u8], roots: &[u8], codes: &[u8]) -> Option<Vec<u8>> {
    let entries: Vec<Entry> = serde_json::from_slice(entries).ok()?;
    let mut r = Reader::new(roots);
    let (hosts, issuers) = (read_roots(&mut r)?, read_roots(&mut r)?);
    let codes = read_totps(codes)?;
    if !r.finished() || hosts != entries.len() || issuers != codes.len() {
        return None;
    }
    let mut f = Frame::new();
    let got = plan(&entries, &codes);
    f.count(got.len() as u32);
    for p in &got {
        match p {
            Placement::Attach(id) => f.u8(0).str(id),
            Placement::AlreadyThere(id) => f.u8(1).str(id),
            Placement::NewLogin(site) => f.u8(2).str(site),
            Placement::Place(ids) => {
                f.u8(3).count(ids.len() as u32);
                for id in ids {
                    f.str(id);
                }
                &mut f
            }
        };
    }
    Some(f.into_vec())
}
