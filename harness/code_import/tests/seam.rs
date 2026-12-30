//! The reference reproduces the vectors; the Blood library does too; the
//! two agree on fresh random cases, most of them damaged.

use std::collections::BTreeMap;
use std::panic::{catch_unwind, AssertUnwindSafe};
use vb_code_import::{blood::Blood, gen, reference::Reference, seam_c::CSeam, vectors, Case, Seam};
use vb_kit::{Out, Rng, Tally};
use vulti_core::code_import::{parse_migration, plan, Placement};
use vulti_core::totp::Totp;
use vulti_core::vault::Entry;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).ok().and_then(|v| v.parse().ok()).unwrap_or(default)
}

/// What a result says, for counting.
fn outcome(c: &Case, out: Option<&[u8]>) -> &'static str {
    match (c, out) {
        (_, None) => "no result",
        (Case::Plan(..), Some(_)) => "placed",
        (_, Some([1])) => "NotCodeExport",
        (_, Some([2])) => "EncryptedCodeExport",
        (_, Some([3])) => "FileTooLarge",
        (_, Some(b)) if b[17..21] == [0; 4] => "read, no codes",
        _ => "read, with codes",
    }
}

#[test]
fn the_vectors_file_is_what_the_reference_writes() {
    let file = std::fs::read_to_string(vectors::path()).expect("the vectors");
    assert!(file == vectors::text(), "run the vectors binary and review");
}

#[test]
fn the_reference_reproduces_the_vectors() {
    let all = vectors::read();
    assert!(all.len() >= 800);
    let mut t = Tally::new();
    let mut seen: BTreeMap<(&str, &str), usize> = BTreeMap::new();
    for (i, (_, c, want)) in all.iter().enumerate() {
        *seen.entry((c.op(), outcome(c, want.as_deref()))).or_default() += 1;
        for seam in [&Reference as &dyn Seam, &CSeam] {
            t.case(c.op(), i, want.as_deref(), seam.call(c).bytes(), None);
        }
    }
    println!("{}{seen:?}", t.report());
    t.assert_clean();
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(b) = Blood::load() else { return };
    let mut t = Tally::new();
    for (i, (name, c, want)) in vectors::read().iter().enumerate() {
        let got = b.call(c);
        let trap = b.trap();
        if got.bytes() != want.as_deref() || trap.is_some() {
            println!("vector {i}: {name}");
        }
        t.case(c.op(), i, want.as_deref(), got.bytes(), trap.as_ref());
    }
    println!("{}", t.report());
    t.assert_clean();
}

#[test]
fn blood_agrees_on_random_cases() {
    let Some(b) = Blood::load() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 5000), env("VB_DIFF_SEED", 1));
    let mut r = Rng::new(seed);
    let mut t = Tally::new();
    let mut seen: BTreeMap<(&str, &str), usize> = BTreeMap::new();
    let (mut damaged, mut panics) = (0, 0);
    for i in 0..n as usize {
        let (c, d) = gen::any_case(&mut r);
        damaged += d as usize;
        let Ok(want) = catch_unwind(AssertUnwindSafe(|| Reference.call(&c))) else {
            panics += 1;
            println!("case {i}: THE REFERENCE PANICS on {c:?}");
            continue;
        };
        *seen.entry((c.op(), outcome(&c, want.bytes()))).or_default() += 1;
        let got = b.call(&c);
        let trap = b.trap();
        if (got != want || trap.is_some()) && t.mismatches() < 5 {
            println!("case {i}: {}", c.inputs().iter().map(|x| x.escape_ascii().to_string()).collect::<Vec<_>>().join(" | "));
        }
        t.case(c.op(), i, want.bytes(), got.bytes(), trap.as_ref());
    }
    println!("seed {seed}: {n} cases, {damaged} damaged, {panics} reference panics\n{}{seen:?}", t.report());
    assert_eq!(panics, 0);
    t.assert_clean();
}

/// The roots are the caller's to work out, and it matters how: with the rule
/// of 6fa515bb (`released_site` is that one), or with `normalize_host` for a
/// login's host, `plan` in Blood answers otherwise than the Rust. So the cases
/// reach what changed.
#[test]
fn other_rules_for_the_roots_give_other_answers() {
    use vulti_core::sites::{released_site, site_of_login};
    let Some(b) = Blood::load() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1));
    let fixed = gen::site_edges().into_iter().map(|(_, e, c)| (e, c));
    let random: Vec<_> = (0..env("VB_DIFF_CASES", 5000) / 6).map(|_| gen::plan_sites(&mut r)).collect();
    let mut differ = [[0usize; 4]; 2];
    let mut n = [0; 2];
    for (kind, (e, c)) in fixed.map(|x| (0, x)).chain(random.into_iter().map(|x| (1, x))) {
        n[kind] += 1;
        let rules: [(gen::Rule, gen::Rule); 4] =
            [(site_of_login, gen::any_host), (gen::any_host, gen::any_host), (site_of_login, released_site), (released_site, released_site)];
        for (i, (login, issuer)) in rules.into_iter().enumerate() {
            let case = gen::plan_with(&e, &c, login, issuer);
            differ[kind][i] += (b.call(&case) != Reference.call(&case)) as usize;
            assert!(b.trap().is_none());
        }
    }
    for (kind, name) in ["fixed", "random"].iter().enumerate() {
        let [now, hosts, issuers, both] = differ[kind];
        println!("{name}, {} vaults: {now} differ by the rules of now; by normalize_host for logins {hosts}; by 6fa515bb's rule for issuers {issuers}, for both {both}", n[kind]);
        assert_eq!(now, 0);
        assert!(hosts > 0 && issuers > 0 && both > 0);
    }
}

#[test]
fn a_small_buffer_is_refused_and_an_exact_one_is_enough() {
    let Some(b) = Blood::load() else { return };
    let lib = vb_kit::Lib::load("code_import").unwrap();
    type One = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
    let f: One = unsafe { lib.sym("vb_code_import_export") }.unwrap();
    let text = b"otpauth://totp/a?secret=GEZDGNBV";
    let Out::Bytes(want) = b.call(&Case::Export(text.to_vec())) else { panic!() };
    lib.enter_thread();
    let mut buf = vec![0xAA; want.len()];
    assert_eq!(unsafe { f(text.as_ptr(), text.len(), buf.as_mut_ptr(), want.len() - 1) }, vb_kit::VB_TOO_SMALL);
    assert!(buf.iter().all(|x| *x == 0xAA), "nothing written");
    assert_eq!(unsafe { f(text.as_ptr(), text.len(), buf.as_mut_ptr(), want.len()) }, want.len() as i32);
    assert_eq!(buf, want);
}

/// Every character, alone and around a "Σ", lower-cased as Rust does it:
/// `plan` compares lower-cased names, so a login whose username is Rust's
/// lower case of the account gets the code. A million calls: run it with
/// `--release -- --ignored`.
#[test]
#[ignore]
fn blood_lower_cases_every_character_as_rust_does() {
    let Some(b) = Blood::load() else { return };
    let all: Vec<char> = (0..=0x10FFFFu32).filter_map(char::from_u32).collect();
    let mut t = Tally::new();
    for (i, chunk) in all.chunks(8).enumerate() {
        for form in 0..5 {
            let mut entries = Vec::new();
            let mut codes = Vec::new();
            for (n, c) in chunk.iter().enumerate() {
                let account = match form {
                    0 => format!("x{c}x"),
                    1 => format!("aΣ{c}"),
                    2 => format!("{c}Σ"),
                    3 => format!("a{c}Σ"),
                    _ => format!("aΣ{c}a"),
                };
                // Two logins a site, so that only the username decides.
                let host = format!("s{n}.com");
                let mut login = |id: String, username: String| {
                    entries.push(Entry { id, host: host.clone(), username, ..Entry::default() })
                };
                login(format!("yes{n}"), account.to_lowercase());
                login(format!("no{n}"), "-".into());
                codes.push(Totp::from_secret("GEZD", &host, "").map(|t| Totp { account, ..t }).unwrap());
            }
            let c = gen::plan_case(&entries, &codes);
            let want = Reference.call(&c);
            let got = b.call(&c);
            t.case("lower", i, want.bytes(), got.bytes(), b.trap().as_ref());
        }
    }
    println!("{}", t.report());
    t.assert_clean();
}

/// The reference is wired up to what Vulti's own tests expect.
#[test]
fn the_reference_is_vultis_own() {
    let c = parse_migration("otpauth-migration://offline?data=CjQKCgAA%2B%2B%2B%2B%2B%2B%2B%2B%2B%2B8SEWFsaWNlQGV4YW1wbGUuY29tGgtleGFtcGxlLmNvbSADKAEwADgAEAEYAiABKJIh").unwrap();
    assert_eq!((c.batch_index, c.batch_size, c.batch_id), (1, 2, 4242));
    assert_eq!(c.codes[0].secret, "AAAPX3567PX3567P");
    assert_eq!(plan(&[], &c.codes), [Placement::NewLogin("example.com".into())]);
}
