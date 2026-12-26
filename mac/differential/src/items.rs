//! Items, IDs and Wi-Fi codes read from a photo, and the gallery's pictures.
//!
//! The generators of zones, barcodes, printed text and Wi-Fi codes are those of
//! harness-idscan and harness-item; the fixed inputs for IDs are the vectors'
//! of idscan, answered here anew by vulti-ffi.

use crate::common::*;
use crate::entries::{item, some_text};
use std::sync::atomic::{AtomicI64, Ordering::Relaxed};
use vulti_ffi::*;

// --------------------------------------------------------- the clock, fixed

/// What the system's clock says to `id_from_text`; i64::MIN: the real one.
static CLOCK: AtomicI64 = AtomicI64::new(i64::MIN);

/// In the place of the C library's, for this program: what `SystemTime::now`
/// reads. (The other clocks are the kernel's.)
#[no_mangle]
pub unsafe extern "C" fn clock_gettime(id: i32, to: *mut [i64; 2]) -> i32 {
    if id == 0 && CLOCK.load(Relaxed) != i64::MIN {
        *to = [CLOCK.load(Relaxed), 0];
        return 0;
    }
    real_time(id, to)
}
#[cfg(not(target_os = "macos"))]
unsafe fn real_time(id: i32, to: *mut [i64; 2]) -> i32 {
    extern "C" { fn syscall(n: i64, ...) -> i64; }
    syscall(if cfg!(target_arch = "x86_64") { 228 } else { 113 }, id, to) as i32
}
#[cfg(target_os = "macos")]
unsafe fn real_time(id: i32, to: *mut [i64; 2]) -> i32 {
    extern "C" { fn clock_gettime_nsec_np(id: i32) -> u64; }
    let n = clock_gettime_nsec_np(id) as i64;
    *to = [n / 1_000_000_000, n % 1_000_000_000];
    0
}

/// The Rust with the clock at `at`, which Blood is given: 0 before 1970.
fn zone_case(lines: &[String], at: i64) {
    CLOCK.store(at, Relaxed);
    let found = id_from_text(lines.to_vec());
    CLOCK.store(i64::MIN, Relaxed);
    let now = at.max(0) as u64;
    assert!(found == vulti_core::idscan::from_mrz_lines_at(lines, now).map(Item::from), "the clock was not the one given");
    case("id_from_text", &[&F::default().texts(lines).0], &[now], found.map(|i| F::default().item(&i).0));
}

// ------------------------------------------- harness-idscan's generators

trait More {
    fn range(&mut self, lo: u64, hi: u64) -> u64;
    fn odds(&mut self, num: u64, den: u64) -> bool;
    fn of<'a, T>(&mut self, of: &'a [T]) -> &'a T;
}
impl More for Rng {
    fn range(&mut self, lo: u64, hi: u64) -> u64 { lo + self.below(hi - lo) }
    fn odds(&mut self, num: u64, den: u64) -> bool { self.below(den) < num }
    fn of<'a, T>(&mut self, of: &'a [T]) -> &'a T { &of[self.below(of.len() as u64) as usize] }
}

/// 24 December 2026.
const NOW: u64 = 1_798_070_400;
/// Times at the edges of the century rule and of the calendar: no clock,
/// the ends of years (a leap year's too), the last day that counts, any.
const NOWS: &[u64] = &[
    0, 1_767_225_599, 1_767_225_600, 1_798_761_599, 1_798_761_600, 1_830_297_600, 1_835_395_199,
    1_835_395_200, 4_102_444_799, 4_102_444_800, 4_107_542_400, 7_258_118_399, 7_258_118_400, i64::MAX as u64,
];
/// Characters that Rust's text functions treat in a way of their own:
/// one that lowercases or uppercases to several, whitespace past ASCII,
/// sigma, digits that are not ASCII, marks, wide ones.
const ODD: &[&str] = &[
    "°", "é", "É", "ß", "ŉ", "ﬁ", "ﬃ", "İ", "ı", "ſ", "ǆ", "ǅ", "Σ", "ς", "σ", "ΐ", "ᾳ", "ᾼ", "և",
    "K", "Å", "٣", "５", "Ａ", "\u{301}", "\u{ad}", "\u{200d}", "·", "’", "中", "😀", "𐐀", "\u{a0}",
    "\u{85}", "\u{2003}", "\u{2028}", "\u{3000}", "\u{200b}", "\u{b}", "\u{1f}", "\t", "\0", "«", "‹",
    "〈", "ª", "Ⓐ", "ⓐ", "ʼ", "ẞ", "ﬅ", "Ꭰ", "ꭰ", "ა", "Ა",
];

const GIVEN: &[&str] = &[
    "ANNA", "MARIA", "JOHN", "PAUL", "AJ", "BT", "JO", "SAM", "O'NEIL", "JEAN-LUC", "MARY ANN",
    "XIU", "KRZ", "Y", "LIÊN", "ÖZGÜR", "ΟΔΥΣΣΕΥΣ", "ΓΙΏΡΓΟΣ", "İPEK", "STRAUß", "Ǆ", "ǅAK", "ALΣ'",
];
const FAMILY: &[&str] = &[
    "ERIKSSON", "SMITH", "DOE", "SAMPLE", "CITIZEN", "NG", "VAN DER BERG", "MC", "LEE", "PLE",
    "D'SOUZA", "SMITH-JONES", "PAPADOPOULOΣ", "ΧΡΉΣΤΟΣ", "ﬁSCHER", "MUÑOZ",
];

fn digits(r: &mut Rng, n: usize) -> String {
    (0..n).map(|_| (b'0' + r.below(10) as u8) as char).collect()
}

fn alnum(r: &mut Rng, n: usize) -> String {
    const A: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ01234567890123456789O0";
    (0..n).map(|_| *r.of(A) as char).collect()
}

/// One small damage to a line: a character replaced, dropped, doubled,
/// added, lower-cased, or the end cut.
fn damage(r: &mut Rng, s: &str) -> String {
    let mut c: Vec<char> = s.chars().collect();
    if c.is_empty() {
        return r.of(ODD).to_string();
    }
    let at = r.below(c.len() as u64) as usize;
    match r.below(9) {
        0 => c[at] = r.of(ODD).chars().next().unwrap(),
        1 => c.insert(at, r.of(ODD).chars().next().unwrap()),
        2 => {
            c.remove(at);
        }
        3 => c.insert(at, c[at]),
        4 => c.truncate(at),
        5 => c.insert(at, ' '),
        6 => c[at] = (0x20 + r.below(0x5F) as u8) as char,
        7 => {
            for x in &mut c {
                *x = x.to_ascii_lowercase();
            }
        }
        _ => {
            // What a reader takes one character for another.
            const PAIRS: &[(char, char)] = &[
                ('0', 'O'), ('O', '0'), ('1', 'I'), ('1', 'L'), ('5', 'S'), ('8', 'B'), ('2', 'Z'),
                ('6', 'G'), ('0', 'D'), ('0', 'Q'), ('<', '«'), ('<', '‹'), ('<', '〈'), ('<', '('),
                ('<', '['), ('<', '{'), ('C', 'D'), ('/', '-'), ('/', '.'), (' ', '\u{a0}'),
            ];
            let (a, b) = *r.of(PAIRS);
            let all = r.odds(1, 2);
            for x in &mut c {
                if *x == a {
                    *x = b;
                    if !all {
                        break;
                    }
                }
            }
        }
    }
    c.into_iter().collect()
}

fn maybe_damage(r: &mut Rng, s: String, num: u64, den: u64) -> String {
    let mut s = s;
    while r.odds(num, den) {
        s = damage(r, &s);
    }
    s
}

// ------------------------------------------------ machine-readable zones

/// ICAO 9303's check digit.
fn check(field: &str) -> char {
    let sum: u32 = field
        .bytes()
        .enumerate()
        .map(|(i, b)| {
            let v = match b {
                b'0'..=b'9' => b - b'0',
                b'A'..=b'Z' => b - b'A' + 10,
                _ => 0,
            } as u32;
            v * [7, 3, 1][i % 3]
        })
        .sum();
    char::from(b'0' + (sum % 10) as u8)
}

/// A field and its check digit: right, or (one time in `wrong`) off.
fn checked(r: &mut Rng, field: &str, wrong: u64) -> String {
    let mut d = check(field);
    if r.odds(1, wrong) {
        d = *r.of(&['0', '1', '7', '9', '<', 'O', 'X', 'B']);
    } else if r.odds(1, 12) {
        d = match d {
            '0' => *r.of(&['O', 'D', 'Q', '<']),
            '1' => *r.of(&['I', 'L']),
            '2' => 'Z',
            '5' => 'S',
            '6' => 'G',
            '8' => 'B',
            d => d,
        };
    }
    format!("{field}{d}")
}

fn pad(s: &str, n: usize) -> String {
    let mut s: String = s.chars().take(n).collect();
    while s.chars().count() < n {
        s.push('<');
    }
    s
}

fn zone_date(r: &mut Rng) -> String {
    match r.below(12) {
        0 => format!("{:02}{:02}{:02}", r.below(100), r.below(20), r.below(40)),
        1 => format!("{:02}<<<<", r.below(100)),
        2 => alnum(r, 6),
        _ => format!("{:02}{:02}{:02}", r.below(100), r.range(1, 13), r.range(1, 32)),
    }
}

fn zone_name(r: &mut Rng) -> String {
    let word = |s: &str| s.replace([' ', '-', '\''], "<");
    let mut n = word(r.of(FAMILY));
    if !r.odds(1, 12) {
        n.push_str("<<");
        for i in 0..r.range(0, 4) {
            if i > 0 {
                n.push('<');
            }
            n.push_str(&word(r.of(GIVEN)));
        }
    }
    if r.odds(1, 20) {
        n.insert(0, '<');
    }
    n
}

/// What the last check digit of a zone covers, before it.
fn last_digit(r: &mut Rng, line: &str, covered: &str) -> String {
    format!("{line}{}", checked(r, covered, 12).pop().unwrap())
}

/// A document's zone lines, right but for the odd check digit, and its number.
fn zone(r: &mut Rng) -> (Vec<String>, String) {
    const DOC: &[&str] = &["P<", "PM", "I<", "ID", "AC", "C<", "V<", "VN", "X<", "<P", "1D"];
    const STATE: &[&str] = &["UTO", "D<<", "AUS", "GBR", "USA", "DEU", "<<<", "D<E", "NZL"];
    let doc = if r.odds(9, 10) { r.of(&DOC[..8]) } else { r.of(DOC) };
    let head = format!("{doc}{}", r.of(STATE));
    let len = r.range(5, 10) as usize;
    let number = pad(&alnum(r, len), 9);
    let (born, until) = (zone_date(r), zone_date(r));
    let (born, until) = (checked(r, &born, 10), checked(r, &until, 10));
    let sex = *r.of(&["F", "M", "<"]);
    let kind = r.below(3);
    if kind == 2 {
        let first = if r.odds(1, 4) {
            // A number too long for its field.
            let n = r.range(0, 12) as usize;
            let rest = alnum(r, n);
            let full = format!("{number}{rest}");
            let d = checked(r, &full, 8).pop().unwrap();
            format!("{head}{number}<{rest}{d}")
        } else {
            format!("{head}{}", checked(r, &number, 10))
        };
        let first = pad(&first, 30);
        let more = pad(if r.odds(1, 3) { "12A34" } else { "" }, 11);
        let covered = format!("{}{born}{until}{more}", &first[5..]);
        let second = last_digit(r, &format!("{born}{sex}{until}UTO{more}"), &covered);
        return (vec![first, second, pad(&zone_name(r), 30)], number);
    }
    let n = if kind == 0 { 44 } else { 36 };
    let extra = if r.odds(1, 2) { alnum(r, 7) } else { String::new() };
    let mut digit = checked(r, &number, 10);
    let mut extra = pad(&extra, n - 29);
    if n == 44 {
        let field = pad(&extra, 14);
        extra = checked(r, &field, 12);
    } else if r.odds(1, 6) {
        // A number too long for its field.
        let len = r.range(0, 7) as usize;
        let rest = alnum(r, len);
        let full = checked(r, &format!("{number}{rest}"), 8);
        digit = format!("{number}<");
        extra = pad(&full[9..], 7);
    }
    let covered = format!("{digit}{born}{until}{extra}");
    let line = format!("{digit}UTO{born}{sex}{until}{extra}");
    let second = if doc.starts_with('V') { pad(&line, n) } else { last_digit(r, &line, &covered) };
    (vec![pad(&format!("{head}{}", zone_name(r)), n), second], number)
}

const NOISE: &[&str] = &[
    "PASSPORT", "Surname / Nom", "ERIKSSON", "N° du passeport", "", "   ", "REPUBLIC OF UTOPIA",
    "THIS LINE IS LONG ENOUGH TO LOOK LIKE A ZONE", "AAAAAAAAAAAAAAAAAAAAAAAAA<<BBBBBBBBBBBBBBBBB",
    "P<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<", "12 MAR 2030",
];

fn random_zone(r: &mut Rng) -> (Vec<String>, u64) {
    let (mut z, number) = zone(r);
    if r.odds(1, 3) {
        // The fillers at the end dropped, or a few characters too many.
        for l in &mut z {
            if r.odds(1, 2) {
                let keep = l.trim_end_matches('<').len() + r.below(4) as usize;
                l.truncate((0..=keep.min(l.len())).rev().find(|&i| l.is_char_boundary(i)).unwrap());
            } else if r.odds(1, 3) {
                for _ in 0..r.range(1, 5) {
                    l.push('<');
                }
            } else if r.odds(1, 2) {
                for _ in 0..r.range(1, 5) {
                    l.pop();
                }
            }
        }
    }
    let mut z: Vec<String> = z.into_iter().map(|l| maybe_damage(r, l, 1, 6)).collect();
    if r.odds(1, 20) {
        z.reverse();
    }
    let mut lines: Vec<String> = Vec::new();
    if r.odds(1, 2) {
        // The number as the page prints it, read right or not.
        let number = maybe_damage(r, number.trim_end_matches('<').to_owned(), 1, 3);
        lines.push(format!("{}{number}{}", r.of(&["", "No. ", "(", "N° "]), r.of(&["", " F", ")", "."])));
    }
    for _ in 0..r.below(4) {
        lines.push(r.of(NOISE).to_string());
    }
    if r.odds(1, 10) {
        lines.extend(zone(r).0);
    }
    for l in z {
        lines.push(l);
        if r.odds(1, 25) {
            lines.push(r.of(NOISE).to_string());
        }
    }
    for _ in 0..r.below(3) {
        lines.push(r.of(NOISE).to_string());
    }
    let now = match r.below(4) {
        0 => *r.of(NOWS),
        1 => r.below(8_000_000_000),
        _ => NOW,
    };
    (lines, now)
}

// -------------------------------------------------------------- barcodes

fn code_date(r: &mut Rng) -> String {
    let (y, m, d) = (r.range(1880, 2220), r.range(1, 13), r.range(1, 32));
    match r.below(12) {
        0 => digits(r, 8),
        1 => format!("{m:02}/{d:02}/{y}"),
        2 => format!("{y}-{m:02}-{d:02}"),
        3 => format!("{m:02}{d:02}{:02}", y % 100),
        4 => "NONE".into(),
        5..=7 => format!("{y}{m:02}{d:02}"),
        _ => format!("{m:02}{d:02}{y}"),
    }
}

fn code_value(r: &mut Rng, id: &str) -> String {
    match id {
        "DAQ" => {
            let n = r.range(1, 14) as usize;
            alnum(r, n)
        }
        "DAC" | "DCT" | "DAD" => match r.below(8) {
            0 => "NONE".into(),
            1 => format!("{},{}", r.of(GIVEN), r.of(GIVEN)),
            _ => r.of(GIVEN).to_string(),
        },
        "DCS" => r.of(FAMILY).to_string(),
        "DAA" => {
            let mut v = vec![r.of(FAMILY).to_string()];
            for _ in 0..r.below(5) {
                v.push(if r.odds(1, 8) { String::new() } else { r.of(GIVEN).to_string() });
            }
            v.join(*r.of(&[",", ", ", " ,", "\u{a0},"]))
        }
        "DBA" | "DBB" | "DBD" => code_date(r),
        "DAJ" => r.of(&["CA", "NY", "ON", "NT", "none", "Ça"]).to_string(),
        "DCG" => r.of(&["USA", "CAN", "None", "MEX, N"]).to_string(),
        _ => r.of(&["1", "064 in", "BRO", "NONE", "DLDAQX", "ID", "é"]).to_string(),
    }
}

fn random_barcode(r: &mut Rng) -> String {
    let mut ids: Vec<&str> = Vec::new();
    for id in ["DAQ", "DAC", "DCT", "DCS", "DAD", "DAA", "DBA", "DBB", "DBD", "DAJ", "DCG"] {
        let odds = match id {
            "DAQ" => 14,
            "DCT" | "DAA" => 4,
            _ => 12,
        };
        if r.odds(odds, 15) {
            ids.push(id);
        }
    }
    for _ in 0..r.below(6) {
        ids.push(*r.of(&["DAU", "DCF", "DAQ", "DCS", "DBC", "ZCA", "DB1", "dAQ", "DA", "DBA", "DDB"]));
    }
    for i in (1..ids.len()).rev() {
        if r.odds(1, 3) {
            ids.swap(i, r.below(i as u64 + 1) as usize);
        }
    }
    let sep = *r.of(&["\n", "\n", "\n", "\r", "\r\n", "\u{1e}", "\n\n", " \n ", "\u{1d}"]);
    let mark = *r.of(&["DL", "DL", "DL", "ID", "EN", "dl"]);
    let version = r.range(1, 11);
    let mut t = match r.below(14) {
        0 => format!("@\n\u{1e}\rAAMVA 6360{version:02}01{mark}00390187{mark}"),
        1 => format!("AAMVA6360{version:02}{mark}"),
        2 => format!("ANSI 636014{version:02}0102{mark}00410288ZC03290024{mark}ZC"),
        3 => String::from("@\n\u{1e}\r"),
        4 => format!("@{}ANSI 636014{mark}", "é".repeat(r.range(10, 22) as usize)),
        5 => format!("@\n\u{1e}\rANSI 636014{version:02}{mark}\n"),
        _ => format!("@\n\u{1e}\rANSI 636014{version:02}0102DL00410288ZC03290024{mark}"),
    };
    for (i, id) in ids.iter().enumerate() {
        if i > 0 {
            t.push_str(sep);
        }
        t.push_str(id);
        t.push_str(&code_value(r, id));
        if r.odds(1, 15) {
            t.push_str(r.of(&["  ", "\t", "\u{a0}", "\u{3000}", "\u{85}"]));
        }
    }
    if r.odds(1, 2) {
        t.push('\r');
    }
    maybe_damage(r, t, 1, 6)
}

// ---------------------------------------------------------- printed text

const MONTHS: &[&str] = &[
    "JAN", "Feb", "MAR", "April", "MAY", "JUNE", "Jul", "AUG", "SEPT", "OCT", "NOV", "DEC", "XXX",
];

fn print_date(r: &mut Rng) -> String {
    let (d, m) = (r.range(1, 32), r.range(1, 13));
    let y = match r.below(8) {
        0 => r.range(2600, 2700),
        1 => r.range(1000, 3100),
        _ => r.range(1940, 2040),
    };
    let s = *r.of(&["/", "-", ".", " ", ",", " / "]);
    let mut t = match r.below(9) {
        0 => format!("{y}{s}{m:02}{s}{d:02}"),
        1 | 2 => format!("{d:02} {} {y}", r.of(MONTHS)),
        3 => format!("{:02}{s}{:02}{s}{y}", r.below(40), r.below(20)),
        4 => format!("{m:02}/{y}"),
        5 => format!("{m:02}/{:02}", y % 100),
        6 => format!("{d}{s}{m}{s}{y}"),
        _ => format!("{d:02}{s}{m:02}{s}{y}"),
    };
    if r.odds(1, 10) {
        t.push_str("(A)");
    }
    t
}

fn print_number(r: &mut Rng) -> String {
    match r.below(10) {
        0 => "4111 1111 1111 1111".into(),
        1 => format!("{} {} {}", digits(r, 4), digits(r, 5), digits(r, 1)),
        2 => format!("{} {} {}{}", digits(r, 3), digits(r, 3), digits(r, 3), r.of(&["A", "", "é", "AB"])),
        3 => format!("{} {} {} {}", digits(r, 4), digits(r, 4), digits(r, 4), digits(r, 4)),
        4 => format!("{}-{}", digits(r, 3), digits(r, 4)),
        5 => {
            let n = r.range(3, 17) as usize;
            alnum(r, n)
        }
        _ => {
            let n = r.range(3, 22) as usize;
            digits(r, n)
        }
    }
}

fn print_name(r: &mut Rng) -> String {
    match r.below(6) {
        0 => r.of(GIVEN).to_string(),
        1 => r.of(FAMILY).to_string(),
        2 => format!("{} {} {}", r.of(GIVEN), r.of(GIVEN), r.of(FAMILY)),
        3 => format!("{} {} {}", r.of(&["1", "I", "l", "|", "2", "12", "ı"]), r.of(GIVEN), r.of(FAMILY)),
        _ => format!("{} {}", r.of(GIVEN), r.of(FAMILY)),
    }
}

fn random_printed(r: &mut Rng) -> (Vec<String>, Vec<String>) {
    const LABEL: &[&str] = &[
        "Licence No", "LICENCE NO.", "License Number", "LICENCENO", "LICENDE NO", "Lic No", "DL NO",
        "LICENCE #", "Card Number", "CARD NO", "CRN", "Number", "No", "N°", "Expiry", "EXPIRES",
        "Exp Date", "EXP", "EXPIRY DATE", "Expirv", "LICENCE EXPIRY", "Date of Issue", "ISSUED",
        "Issue Date", "DATEOFISSUE", "DATE OF BIRTH", "Valid To", "VALID THRU", "valid until",
        "VALIDTO", "VALID T0", "3. LICENCE NUMBER", "XLICENCE NO", "éLICENDE NO", "°LICENDE NO",
    ];
    const HEAD: &[&str] = &[
        "DRIVER LICENCE", "Driver License", "medicare", "DRIVER LICENCE Victoria Australia",
        "NORTHERN TERRITORY OF AUSTRALIA", "NEW SOUTH WALES", "Queensland", "WESTERN AUSTRALIA",
        "SOUTH AUSTRALIA", "TASMANIA", "Australian Capital Territory", "VICROADS", "VIGTORIA AUSTRALIA",
        "HEALTH CARE CARD", "PROOF OF AGE", "PASSPORT", "VISA", "LICENCE",
    ];
    const OTHER: &[&str] = &[
        "1 SAMPLE ST", "SYDNEY NSW 2000", "SOMEWHERE VIC 3000", "DARWIN NT 0800", "WA 60O0",
        "Class C", "LR", "MR", "LR MR", "R", "SIGNATURE", "THE HOLDER OF", "", "  ", "BOX RD", "SAM  ST",
        "- '", "N° personnel", "ACT 2600", "CONDITIONS S", "MAY",
    ];
    let head = match r.below(4) {
        0 => Some("DRIVER LICENCE"),
        1 => Some("Medicare"),
        _ => None,
    };
    let side = |n: u64, r: &mut Rng| -> Vec<String> {
        let mut v: Vec<String> = Vec::new();
        for _ in 0..n {
            let l = match r.below(12) {
                0 | 1 => r.of(HEAD).to_string(),
                2 | 3 => print_name(r),
                4 => print_date(r),
                5 => print_number(r),
                6 => r.of(OTHER).to_string(),
                7 => format!("{}  {}", r.of(LABEL), r.of(LABEL)),
                8 => r.of(LABEL).to_string(),
                9 => format!("{}{}{}", r.of(LABEL), r.of(&[" ", ": ", ". ", "", " é"]), print_number(r)),
                10 => format!("{} {} {}", r.of(LABEL), print_date(r), r.of(&["", "A", "01/02/1980"])),
                _ => format!("{} {}", r.of(LABEL), print_date(r)),
            };
            v.push(maybe_damage(r, l, 1, 10));
        }
        v
    };
    let n = r.range(1, 13);
    let mut front = side(n, r);
    if let Some(h) = head {
        front.insert(r.below(front.len() as u64 + 1) as usize, h.into());
    }
    let n = if r.odds(1, 2) { 0 } else { r.range(1, 6) };
    let back = side(n, r);
    (front, back)
}


/// A zone with every digit right for `number`, which the zone or the page, or
/// both, show as a reader may take it: read, mended from the page, or refused.
fn misread(r: &mut Rng) -> Vec<String> {
    let look = |r: &mut Rng, s: &str| -> String {
        s.chars().map(|c| match "0O1L5S6G8B2Z".find(c) { Some(i) if r.odds(1, 3) => b"O0L1S5G6B8Z2"[i] as char, _ => c }).collect()
    };
    let with = |f: String| format!("{f}{}", check(&f));
    let number: String = (0..r.range(5, 10)).map(|_| *r.of(b"0O1L5S6G8B2Z347AK") as char).collect();
    let shown = if r.odds(2, 3) { look(r, &number) } else { number.clone() };
    let (born, until) = (with(format!("{:02}0{}1{}", r.below(100), r.range(1, 10), r.below(10))), with(format!("{:02}1{}28", r.below(100), r.below(3))));
    let (digit, name) = (check(&number), zone_name(r));
    let field = pad(&shown, 9);
    let mut z = match r.below(3) {
        0 => {
            let more = with(pad("", 14));
            vec![pad(&format!("P<UTO{name}"), 44), format!("{field}{digit}UTO{born}F{until}{more}{}", check(&format!("{}{digit}{born}{until}{more}", pad(&number, 9))))]
        }
        1 => vec![pad(&format!("I<UTO{name}"), 36), format!("{field}{digit}UTO{born}F{until}<<<<<<<{}", check(&format!("{}{digit}{born}{until}<<<<<<<", pad(&number, 9))))],
        _ => {
            let first = pad(&format!("I<UTO{field}{digit}"), 30);
            let covered = format!("{}{digit}{}{born}{until}<<<<<<<<<<<", pad(&number, 9), "<".repeat(15));
            vec![first, format!("{born}F{until}UTO<<<<<<<<<<<{}", check(&covered)), pad(&format!("{name}<<"), 30)]
        }
    };
    for _ in 0..r.below(3) { z.push(if r.odds(1, 2) { number.clone() } else { format!("No. {}", look(r, &number)) }); }
    z
}

/// The vectors' inputs, as frames: operation and arguments.
fn vectors() -> Vec<(&'static str, Vec<Vec<u8>>)> {
    let hex = |s: &str| (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect::<Vec<u8>>();
    include_str!("../../../vectors/idscan.jsonl").lines().map(|l| {
        let args = l.strip_prefix("{\"args\":[").unwrap();
        let (args, rest) = args.split_once("],\"op\":\"").unwrap();
        (rest.split('"').next().unwrap(), args.split(',').map(|a| hex(a.trim_matches('"'))).collect())
    }).collect()
}

/// A frame of texts read; `None` for one that is no such thing.
fn lines_of(f: &[u8]) -> Option<Vec<String>> {
    let word = |at: usize| Some(u32::from_le_bytes(f.get(at..at + 4)?.try_into().unwrap()) as usize);
    let (n, mut at, mut all) = (word(0)?, 4, vec![]);
    for _ in 0..n {
        let end = at + 4 + word(at)?;
        all.push(String::from_utf8(f.get(at + 4..end)?.to_vec()).ok()?);
        at = end;
    }
    (at == f.len()).then_some(all)
}

// ----------------------------------------------------------------- items

const NUMBERS: &[&str] = &[
    "", "4", "5", "50", "51", "55", "56", "33", "34", "35", "36", "37", "38", "39", "40", "222", "2220", "2221",
    "2720", "2721", "60", "601", "6011", "6012", "61", "62", "63", "64", "643", "644", "649", "65", "650", "66",
    "3527", "3528", "3589", "3590", "299", "30", "300", "305", "306", "0", "0400", "9999",
    "4111 1111 1111 1111", "4111-1111-1111-1111", "  5500 0000 0000 0004  ", "3782 822463 10005",
    "3056 9309 0259 04", "x4x1x1x1", "٤١١١ ١١١١", "４１１１", "4111\u{a0}1111\u{2009}2222", "6011000000000004",
    "\u{200e}4111 1111 1111 1111\u{200e}", "-4", "+4", "41", "411", "4111", "41112",
    // Around the 8 digits a title and its network need, and the new ranges.
    "4242 424", "4242 4242", "•••• 4242", "3095", "3095 0000", "3094", "3096", "8099", "8100", "8100 0000",
    "8171 9900", "8172", "8172 0000", "5018 0000", "6759 0000", "6304 0000", "2200 0000", "81", "810",
];

const SSH_KEYS: &[&str] = &[
    "", " ", "ssh-ed25519", "ssh-ed25519 AAAA", "ssh-ed25519 AAAA me@laptop", "ssh-ed25519\tAAAA\n me  at\u{a0}work ",
    "ssh-", "ssh- AAAA", "ssh-rsa AAAA", "ssh", "ssh AAAA", "ecdsa-sha2-nistp256 AAAA", "ecdsa AAAA", "ecdsa256-x A",
    "ecds-a A", "sk-ssh-ed25519@openssh.com AAAA", "sk-ecdsa-sha2 AAAA c", "-ecdsa A", "SSH-ed25519 A", "ssh-é ü",
    "ecdsaé-1 A", "\u{3000}ssh-dss\u{3000}AAAA\u{3000}コメント\u{3000}二",
    "-----BEGIN OPENSSH PRIVATE KEY-----\nb3BlbnNz\n-----END OPENSSH PRIVATE KEY-----",
    "---- BEGIN SSH2 PUBLIC KEY ---- AAAA", "AAAAC3NzaC1lZDI1NTE5", "\nssh-rsa AAAA me@a\nssh-rsa BBBB me@b",
    "ssh-ed25519 AAAA\nBBBB", "ssh-ed25519\nAAAA me", " \r\n\u{a0}\n ssh-rsa A b\r\nc", "ssh-rsa A b\rc",
    "sk-ecdsa-sha2-nistp256@openssh.com A", "ssh-rsa-cert-v01@openssh.com A c", "ssh-cert-v01 A", "sk-ssh- A",
    "sk-sk-ssh-rsa A", "ssh-rsa@ A", "@ssh-rsa A", "ecdsa@x A", "ecdsa- A", "ecdsax A", "sk- A", "-cert-v01 A",
];

const QRS: &[&str] = &[
    "", "WIFI:", "WIFI", "wifi", "WiFi:S:a;;", "wifi:S:a;;", " \u{a0}WIFI:S:a;; \n", "WIFI:S:a", "WIFI:S:a;",
    "WIFI:S:;;", "WIFI:S:", "WIFI:S;;", "WIFI:;;", "WIFI::x;S:a;;", "WIFI:s:a;;", "WIFI: s :a;;",
    "WIFI:\u{a0}S\u{3000}:a;;", "WIFI:S: a ;;", "WIFI:S:a;S:b;;", "WIFI:S:;S:b;;", "WIFI:S:a;P:p;;",
    "WIFI:S:a;P:p;P:q;;", "WIFI:S:a;P:;;", "WIFI:S:a;P:p;T:;;", "WIFI:S:a;P:p;T:nopass;;", "WIFI:S:a;P:p;T:NoPass;;",
    "WIFI:S:a;P:p;T: nopass;;", "WIFI:S:a;P:p;T;;", "WIFI:S:a;P:p;T:WEP;;", "WIFI:T:nopass;T:WPA;S:a;P:p;;",
    r"WIFI:S:a\;b\:c\\d\,e\" , r"WIFI:S:\", r"WIFI:\S:a;;", r"WIFI:S\:a;;", r"WIFI:S:a:b:c;;", r"WIFI:S:\é\😀;;",
    "WIFI:S:a;H:true;;extra:S", "WIFI:S:a;;;;", "WIFI:S:é😀שלום;P:\"q\";;", "wıfi:S:a;;", "ＷＩＦＩ:S:a;;",
    "éé:S:a;;", "abcdé:S:a;;", "WIFI :S:a;;", "https://example.com", "WIFI:S:a\nb;P:c\0d;;", "WIFI:ſ:a;S:b;;",
    "WIFI:T: nopass ;S:a;P:p;;", "WIFI:T:\u{a0}NOPASS\n;S:a;P:p;;", "WIFI:S:a;P:;P:p;;", "WIFI:T:;T:nopass;S:a;P:p;;",
    "WIFI:T:WPA;T:nopass;S:a;P:p;;", "WIFI:T:\"nopass\";S:a;P:p;;", "WIFI:T:nopasss;S:a;P:p;;",
    r#"WIFI:S:"ABCD";P:"12\"34";;"#, r#"WIFI:S:\"foo\;bar\\baz\";;"#, r#"WIFI:S:"a\";P:";;"#, r#"WIFI:S:"";S:"b";;"#,
    r#"WIFI:S:"a"b;P:a"b";;"#, r#"WIFI:S:"a" ;P: "b";;"#, r#"WIFI:S:""";P:"""";;"#, r#"WIFI:S:"a;b";;"#,
    r#"WIFI:S:\"a";P:"b\";;"#, r#"WIFI:S:"é"#, r#"WIFI:S:"é""#, r#"WIFI:S:"\""#, r#"WIFI:S:"\"#, r"WIFI:S:a\\", r"WIFI:S\",
    "WIFI:T:SAE;S:a;P:p;;", "WIFI:T:WPA;R:1;S:a;P:p;;", "WIFI:S:a%20b;;", "WIFI:S:ABCD;P:0123456789;;",
    "WIFI:é:x;É:y;S:b;P:c", "\u{200b}WIFI:S:a;;",
];

const CASING: &[char] = &[
    'Σ', 'Σ', 'Σ', 'σ', 'ς', 'A', 'b', 'İ', 'ß', 'ẞ', '\u{301}', '.', '\'', ':', '1', ' ', '\u{ad}', '\u{345}', 'ª',
    'ʰ', 'Ω', '中', '𐐀', '\u{200d}', 'ǅ',
];

fn odd_text(r: &mut Rng) -> String {
    match r.below(5) {
        0 => (0..r.below(14)).map(|_| *r.of(CASING)).collect(),
        1 => (0..r.below(12)).filter_map(|_| char::from_u32(r.below(0x11_0000) as u32)).collect(),
        2 => format!("{}{}", r.of(ODD), some_text(r)),
        _ => some_text(r),
    }
}

/// An item with its kind's own fields, and values its functions branch on.
fn typed(r: &mut Rng, kinds: &[ItemKind]) -> Item {
    // Cards and networks have more to them.
    let k = &kinds[[0, 0, 0, 1, 1, 2, 2, 2, 3, 4, 5, 5][r.below(12) as usize]];
    let mut i = Item { kind: k.kind.clone(), title: if r.odds(1, 3) { odd_text(r) } else { r.pick(&["", "", " \u{a0}"]).into() }, fields: Default::default(), folder: String::new() };
    let keys = k.fields.iter().map(|f| f.key.clone()).chain(["type".into(), "photos".into(), "new".into()]);
    for key in keys.collect::<Vec<_>>() {
        if r.odds(1, 3) { continue; }
        let v = match key.as_str() {
            "number" if r.odds(3, 4) => match r.below(4) { 3 => digits(r, 12), 0 => r.of(NUMBERS).to_string(), 1 => format!("{}{}", r.of(NUMBERS), digits(r, 8)), _ => print_number(r) },
            "network" => r.pick(&["", " ", "Visa", "Amex", " Other "]).into(),
            "name" => format!("{}{}", r.pick(&["", " ", "\u{3000}"]), print_name(r)),
            "issuer" => r.pick(&["ANZ", "NT, AUS", ",AUS", " Chase ", "", "\u{a0},"]).into(),
            "public_key" => r.of(SSH_KEYS).to_string(),
            "type" => r.pick(&["Private key", " API key ", "", " "]).into(),
            "photos" => (0..r.below(6)).map(|_| r.pick(&["a", "", " b ", "\u{a0}c\u{a0}", "e12,e13", "é"])).collect::<Vec<_>>().join(","),
            _ => odd_text(r),
        };
        i.fields.insert(key, v);
    }
    i
}

/// A Wi-Fi code of pieces, right or not.
fn code(r: &mut Rng) -> String {
    let mut s: String = r.pick(&["WIFI:", "WIFI:", "WIFI:", "wifi:", "WiFi:", " WIFI:", "WIFI", "WIFI;", "\u{a0}WIFI:"]).into();
    for _ in 0..r.below(6) {
        s += r.pick(&["S", "S", "S", "P", "P", "T", "s", "p", "t", " S ", "H", "", "R", "SS", "\\S", "ſ"]);
        s += r.pick(&[":", ":", ":", ":", ":", ":", "", "::"]);
        let v = match r.below(6) { 0 => r.pick(&["WPA", "nopass", " NoPass ", "WEP", "SAE"]).into(), 1 => format!("\"{}\"", some_text(r)), _ => odd_text(r) };
        // Escaped, mostly, as a code has it.
        let raw = r.odds(1, 4);
        for c in v.chars() {
            if !raw && matches!(c, '\\' | ';' | ',' | ':') { s.push('\\'); }
            s.push(c);
        }
        s += r.pick(&[";", ";", ";", ";", ";;", "", "\\;"]);
    }
    s + r.pick(&[";", ";;", "", "\\", " \n"])
}

fn on_item(r: &mut Rng, i: &Item) {
    let a = F::default().item(i).0;
    let said = |s: String| Some(F::default().s(&s).0);
    case("item_title", &[&a], &[], said(item_title(i.clone())));
    case("item_photo_label", &[&a], &[], said(item_photo_label(i.clone())));
    case("item_search_text", &[&a], &[], said(item_search_text(i.clone())));
    case("item_photos", &[&a], &[], Some(F::default().texts(&item_photos(i.clone())).0));
    let ids: Vec<String> = (0..r.below(5)).map(|_| r.pick(&["e1", " e2 ", "", "a,b", "\u{a0}", "\u{3000}é", "0123456789abcdef0123456789abcdef"]).into()).collect();
    case("item_with_photos", &[&a, &F::default().texts(&ids).0], &[], Some(F::default().item(&item_with_photos(i.clone(), ids)).0));
    case("wifi_qr", &[&a], &[], wifi_qr(i.clone()).and_then(said));
    if let Some(qr) = wifi_qr(i.clone()) { code_case(&qr); }
}

fn code_case(s: &str) { case("wifi_from_qr", &[s.as_bytes()], &[], wifi_from_qr(s.into()).map(|i| F::default().item(&i).0)); }
fn barcode_case(s: &str) { case("id_from_barcode", &[s.as_bytes()], &[], id_from_barcode(s.into()).map(|i| F::default().item(&i).0)); }
fn printed_case(front: Vec<String>, back: Vec<String>) {
    let (f, b) = (F::default().texts(&front).0, F::default().texts(&back).0);
    case("id_from_printed_text", &[&f, &b], &[], id_from_printed_text(front, back).map(|i| F::default().item(&i).0));
}
fn picture(index: u32, w: u32, h: u32) {
    case("emergency_gallery_picture", &[], &[index as u64, w as u64, h as u64], Some(emergency_gallery_picture(index, w, h)));
}

pub fn cases(r: &mut Rng, scale: u64) {
    let kinds = item_kinds();
    let shown = kinds.iter().fold(F::default().u32(kinds.len() as u32), |f, k| {
        let f = f.s(&k.kind).s(&k.name).s(&k.plural).u32(k.fields.len() as u32);
        k.fields.iter().fold(f, |f, x| f.s(&x.key).s(&x.label).bit(x.secret).bit(x.multiline).s(&x.hint).texts(&x.choices).bit(x.date))
            .s(&k.group).bit(k.titled).texts(&k.types)
    });
    case("item_kinds", &[], &[], Some(shown.0));

    // Fixed: every kind empty and with each field alone; every number, key and code.
    for k in kinds.iter().map(|k| k.kind.as_str()).chain(["", "new", "Card"]) {
        let of = |key: &str, v: &str| Item { kind: k.into(), title: String::new(), fields: [(key.to_string(), v.to_string())].into(), folder: "a//b/./ c ".into() };
        on_item(r, &of("", ""));
        for f in kinds.iter().flat_map(|k| &k.fields) { on_item(r, &of(&f.key, " One, Two ")); }
        for n in NUMBERS { on_item(r, &of("number", n)); }
        for n in SSH_KEYS { on_item(r, &of("public_key", n)); }
    }
    for q in QRS { code_case(q); }
    for (op, args) in vectors() {
        let all: Option<Vec<_>> = args.iter().map(|a| lines_of(a)).collect();
        match (op, all) {
            ("mrz", _) => {
                let Some(lines) = lines_of(&args[0]) else { continue };
                let now = u64::from_le_bytes(args[1].as_slice().try_into().unwrap());
                zone_case(&lines, now.min(i64::MAX as u64) as i64);
                // By a clock before 1970, too.
                if now == 0 { zone_case(&lines, -1); zone_case(&lines, i64::MIN + 1); }
            }
            ("aamva", _) => if let Ok(s) = std::str::from_utf8(&args[0]) { barcode_case(s) },
            ("printed", Some(all)) => printed_case(all[0].clone(), all[1].clone()),
            _ => {}
        }
    }
    // Long ones.
    for n in [1_000, 100_000] {
        code_case(&format!("WIFI:S:{};P:{};;", "é\\;".repeat(n), "\"".repeat(n)));
        barcode_case(&format!("ANSI 636014DLDAQ1\n{}", "DCSX\n".repeat(n / 100)));
        zone_case(&vec!["<".repeat(44); n / 100], NOW as i64);
        printed_case(vec!["LICENCE NO 12-34 ß".into(); n / 100], vec!["1/2/3 ".repeat(n / 10)]);
    }

    for n in 0..20_000 * scale {
        let i = if r.odds(1, 4) { item(r) } else { typed(r, &kinds) };
        on_item(r, &i);
        code_case(&code(r));
        let (lines, now) = random_zone(r);
        zone_case(&lines, now as i64);
        if n % 4 == 0 { zone_case(&misread(r), NOW as i64); }
        barcode_case(&random_barcode(r));
        let (front, back) = random_printed(r);
        printed_case(front, back);
        // What a camera reads that is none of these, or another of them.
        if n % 10 == 0 {
            let s = odd_text(r);
            code_case(&s);
            barcode_case(&lines.join("\n"));
            zone_case(&[s.repeat(5), s.repeat(9), random_barcode(r)], NOW as i64);
            printed_case(lines, vec![s]);
        }
    }

    case("emergency_gallery_count", &[], &[], Some(F::default().u32(emergency_gallery_count()).0));
    for i in (0..200).chain([u32::MAX, u32::MAX - 1, 1 << 31]) {
        case("emergency_gallery_style", &[], &[i as u64], Some(F::default().s(&emergency_gallery_style(i)).0));
    }
    // Every picture small, and at a size that is shared out over threads.
    for i in 0..48 {
        picture(i, 16, 16);
        picture(i, 64, 48);
        picture(i, 320 - i, 240 + 3 * i);
    }
    for (i, w, h) in [(48, 0, 0), (u32::MAX, 0, 40), (95, 15, 17), (3, u32::MAX, 1), (10, 0, 4097), (1 << 31, 40, 30)] { picture(i, w, h); }
    // As the app asks for one to hide a key in, and the largest there is.
    for _ in 0..2 * scale { picture(r.below(48) as u32, 2048, 1536); }
    if scale == 1 { picture(r.below(48) as u32, 5000, 4096); }
    for _ in 0..1_500 * scale { picture(if r.odds(1, 9) { r.next() as u32 } else { r.below(48) as u32 }, r.below(100) as u32, r.below(100) as u32); }
}
