//! Deterministic inputs for the idscan seam: machine-readable zones,
//! licence barcodes and printed text, whole and damaged as a text reader
//! damages them. The same on every run.

use crate::frame_lines;
use vb_kit::Rng;

/// One call: the operation and its framed arguments.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Case {
    pub op: &'static str,
    pub args: Vec<Vec<u8>>,
}

pub fn mrz<S: AsRef<str>>(lines: &[S]) -> Case {
    mrz_at(lines, NOW)
}
pub fn mrz_at<S: AsRef<str>>(lines: &[S], now: u64) -> Case {
    Case { op: "mrz", args: vec![frame_lines(lines), now.to_le_bytes().to_vec()] }
}
/// The time of a zone's case.
pub fn now_of(c: &Case) -> u64 {
    u64::from_le_bytes(c.args[1].as_slice().try_into().expect("eight bytes"))
}
/// 24 December 2026.
pub const NOW: u64 = 1_798_070_400;
/// Times at the edges of the century rule and of the calendar: no clock,
/// the ends of years (a leap year's too), the last day that counts, any.
const NOWS: &[u64] = &[
    0, 1_767_225_599, 1_767_225_600, 1_798_761_599, 1_798_761_600, 1_830_297_600, 1_835_395_199,
    1_835_395_200, 4_102_444_799, 4_102_444_800, 4_107_542_400, 7_258_118_399, 7_258_118_400, u64::MAX,
];
pub fn aamva(text: &str) -> Case {
    Case { op: "aamva", args: vec![text.as_bytes().to_vec()] }
}
pub fn printed<S: AsRef<str>, T: AsRef<str>>(front: &[S], back: &[T]) -> Case {
    Case { op: "printed", args: vec![frame_lines(front), frame_lines(back)] }
}

// ------------------------------------------------------- shared pieces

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
    (0..n).map(|_| *r.pick(A) as char).collect()
}

/// One small damage to a line: a character replaced, dropped, doubled,
/// added, lower-cased, or the end cut.
fn damage(r: &mut Rng, s: &str) -> String {
    let mut c: Vec<char> = s.chars().collect();
    if c.is_empty() {
        return r.pick(ODD).to_string();
    }
    let at = r.below(c.len() as u64) as usize;
    match r.below(9) {
        0 => c[at] = r.pick(ODD).chars().next().unwrap(),
        1 => c.insert(at, r.pick(ODD).chars().next().unwrap()),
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
            let (a, b) = *r.pick(PAIRS);
            let all = r.chance(1, 2);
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
    while r.chance(num, den) {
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
    if r.chance(1, wrong) {
        d = *r.pick(&['0', '1', '7', '9', '<', 'O', 'X', 'B']);
    } else if r.chance(1, 12) {
        d = match d {
            '0' => *r.pick(&['O', 'D', 'Q', '<']),
            '1' => *r.pick(&['I', 'L']),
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
    let mut n = word(r.pick(FAMILY));
    if !r.chance(1, 12) {
        n.push_str("<<");
        for i in 0..r.range(0, 4) {
            if i > 0 {
                n.push('<');
            }
            n.push_str(&word(r.pick(GIVEN)));
        }
    }
    if r.chance(1, 20) {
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
    let doc = if r.chance(9, 10) { r.pick(&DOC[..8]) } else { r.pick(DOC) };
    let head = format!("{doc}{}", r.pick(STATE));
    let len = r.range(5, 10) as usize;
    let number = pad(&alnum(r, len), 9);
    let (born, until) = (zone_date(r), zone_date(r));
    let (born, until) = (checked(r, &born, 10), checked(r, &until, 10));
    let sex = *r.pick(&["F", "M", "<"]);
    let kind = r.below(3);
    if kind == 2 {
        let first = if r.chance(1, 4) {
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
        let more = pad(if r.chance(1, 3) { "12A34" } else { "" }, 11);
        let covered = format!("{}{born}{until}{more}", &first[5..]);
        let second = last_digit(r, &format!("{born}{sex}{until}UTO{more}"), &covered);
        return (vec![first, second, pad(&zone_name(r), 30)], number);
    }
    let n = if kind == 0 { 44 } else { 36 };
    let extra = if r.chance(1, 2) { alnum(r, 7) } else { String::new() };
    let mut digit = checked(r, &number, 10);
    let mut extra = pad(&extra, n - 29);
    if n == 44 {
        let field = pad(&extra, 14);
        extra = checked(r, &field, 12);
    } else if r.chance(1, 6) {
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

pub fn random_mrz(r: &mut Rng) -> Case {
    let (mut z, number) = zone(r);
    if r.chance(1, 3) {
        // The fillers at the end dropped, or a few characters too many.
        for l in &mut z {
            if r.chance(1, 2) {
                let keep = l.trim_end_matches('<').len() + r.below(4) as usize;
                l.truncate((0..=keep.min(l.len())).rev().find(|&i| l.is_char_boundary(i)).unwrap());
            } else if r.chance(1, 3) {
                for _ in 0..r.range(1, 5) {
                    l.push('<');
                }
            } else if r.chance(1, 2) {
                for _ in 0..r.range(1, 5) {
                    l.pop();
                }
            }
        }
    }
    let mut z: Vec<String> = z.into_iter().map(|l| maybe_damage(r, l, 1, 6)).collect();
    if r.chance(1, 20) {
        z.reverse();
    }
    let mut lines: Vec<String> = Vec::new();
    if r.chance(1, 2) {
        // The number as the page prints it, read right or not.
        let number = maybe_damage(r, number.trim_end_matches('<').to_owned(), 1, 3);
        lines.push(format!("{}{number}{}", r.pick(&["", "No. ", "(", "N° "]), r.pick(&["", " F", ")", "."])));
    }
    for _ in 0..r.below(4) {
        lines.push(r.pick(NOISE).to_string());
    }
    if r.chance(1, 10) {
        lines.extend(zone(r).0);
    }
    for l in z {
        lines.push(l);
        if r.chance(1, 25) {
            lines.push(r.pick(NOISE).to_string());
        }
    }
    for _ in 0..r.below(3) {
        lines.push(r.pick(NOISE).to_string());
    }
    let now = match r.below(4) {
        0 => *r.pick(NOWS),
        1 => r.below(8_000_000_000),
        _ => NOW,
    };
    mrz_at(&lines, now)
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
            1 => format!("{},{}", r.pick(GIVEN), r.pick(GIVEN)),
            _ => r.pick(GIVEN).to_string(),
        },
        "DCS" => r.pick(FAMILY).to_string(),
        "DAA" => {
            let mut v = vec![r.pick(FAMILY).to_string()];
            for _ in 0..r.below(5) {
                v.push(if r.chance(1, 8) { String::new() } else { r.pick(GIVEN).to_string() });
            }
            v.join(*r.pick(&[",", ", ", " ,", "\u{a0},"]))
        }
        "DBA" | "DBB" | "DBD" => code_date(r),
        "DAJ" => r.pick(&["CA", "NY", "ON", "NT", "none", "Ça"]).to_string(),
        "DCG" => r.pick(&["USA", "CAN", "None", "MEX, N"]).to_string(),
        _ => r.pick(&["1", "064 in", "BRO", "NONE", "DLDAQX", "ID", "é"]).to_string(),
    }
}

pub fn random_aamva(r: &mut Rng) -> Case {
    let mut ids: Vec<&str> = Vec::new();
    for id in ["DAQ", "DAC", "DCT", "DCS", "DAD", "DAA", "DBA", "DBB", "DBD", "DAJ", "DCG"] {
        let odds = match id {
            "DAQ" => 14,
            "DCT" | "DAA" => 4,
            _ => 12,
        };
        if r.chance(odds, 15) {
            ids.push(id);
        }
    }
    for _ in 0..r.below(6) {
        ids.push(*r.pick(&["DAU", "DCF", "DAQ", "DCS", "DBC", "ZCA", "DB1", "dAQ", "DA", "DBA", "DDB"]));
    }
    for i in (1..ids.len()).rev() {
        if r.chance(1, 3) {
            ids.swap(i, r.below(i as u64 + 1) as usize);
        }
    }
    let sep = *r.pick(&["\n", "\n", "\n", "\r", "\r\n", "\u{1e}", "\n\n", " \n ", "\u{1d}"]);
    let mark = *r.pick(&["DL", "DL", "DL", "ID", "EN", "dl"]);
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
        if r.chance(1, 15) {
            t.push_str(r.pick(&["  ", "\t", "\u{a0}", "\u{3000}", "\u{85}"]));
        }
    }
    if r.chance(1, 2) {
        t.push('\r');
    }
    aamva(&maybe_damage(r, t, 1, 6))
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
    let s = *r.pick(&["/", "-", ".", " ", ",", " / "]);
    let mut t = match r.below(9) {
        0 => format!("{y}{s}{m:02}{s}{d:02}"),
        1 | 2 => format!("{d:02} {} {y}", r.pick(MONTHS)),
        3 => format!("{:02}{s}{:02}{s}{y}", r.below(40), r.below(20)),
        4 => format!("{m:02}/{y}"),
        5 => format!("{m:02}/{:02}", y % 100),
        6 => format!("{d}{s}{m}{s}{y}"),
        _ => format!("{d:02}{s}{m:02}{s}{y}"),
    };
    if r.chance(1, 10) {
        t.push_str("(A)");
    }
    t
}

fn print_number(r: &mut Rng) -> String {
    match r.below(10) {
        0 => "4111 1111 1111 1111".into(),
        1 => format!("{} {} {}", digits(r, 4), digits(r, 5), digits(r, 1)),
        2 => format!("{} {} {}{}", digits(r, 3), digits(r, 3), digits(r, 3), r.pick(&["A", "", "é", "AB"])),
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
        0 => r.pick(GIVEN).to_string(),
        1 => r.pick(FAMILY).to_string(),
        2 => format!("{} {} {}", r.pick(GIVEN), r.pick(GIVEN), r.pick(FAMILY)),
        3 => format!("{} {} {}", r.pick(&["1", "I", "l", "|", "2", "12", "ı"]), r.pick(GIVEN), r.pick(FAMILY)),
        _ => format!("{} {}", r.pick(GIVEN), r.pick(FAMILY)),
    }
}

pub fn random_printed(r: &mut Rng) -> Case {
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
                0 | 1 => r.pick(HEAD).to_string(),
                2 | 3 => print_name(r),
                4 => print_date(r),
                5 => print_number(r),
                6 => r.pick(OTHER).to_string(),
                7 => format!("{}  {}", r.pick(LABEL), r.pick(LABEL)),
                8 => r.pick(LABEL).to_string(),
                9 => format!("{}{}{}", r.pick(LABEL), r.pick(&[" ", ": ", ". ", "", " é"]), print_number(r)),
                10 => format!("{} {} {}", r.pick(LABEL), print_date(r), r.pick(&["", "A", "01/02/1980"])),
                _ => format!("{} {}", r.pick(LABEL), print_date(r)),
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
    let n = if r.chance(1, 2) { 0 } else { r.range(1, 6) };
    let back = side(n, r);
    printed(&front, &back)
}

/// `n` random calls, the three operations in turn, about one in forty with
/// its bytes damaged (bad framing or text that is not UTF-8).
pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed);
    (0..n)
        .map(|i| {
            let mut c = match i % 3 {
                0 => random_mrz(&mut r),
                1 => random_aamva(&mut r),
                _ => random_printed(&mut r),
            };
            if r.chance(1, 40) {
                // (Not a zone's time: it is a number.)
                let k = if c.op == "mrz" { 0 } else { r.below(c.args.len() as u64) as usize };
                r.damage(&mut c.args[k]);
            }
            c
        })
        .collect()
}

// --------------------------------------------------------------- vectors

pub const TD3: [&str; 2] = [
    "P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<",
    "L898902C36UTO7408122F1204159ZE184226B<<<<<10",
];
const TD2: [&str; 2] = [
    "I<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<",
    "D231458907UTO7408122F1204159<<<<<<<6",
];
const TD1: [&str; 3] = [
    "I<UTOD231458907<<<<<<<<<<<<<<<",
    "7408122F1204159UTO<<<<<<<<<<<6",
    "ERIKSSON<<ANNA<MARIA<<<<<<<<<<",
];
pub const US: &str = "@\n\u{1e}\rANSI 636014090102DL00410288ZC03290024DLDAQD1234562\nDCSSAMPLE\nDDEN\nDACJOHN\nDDFN\nDADNONE\nDDGN\nDCAC\nDCBNONE\nDCDNONE\nDBD08312019\nDBB08311977\nDBA08312026\nDBC1\nDAU064 in\nDAYBRO\nDAG2570 24TH STREET\nDAIANYTOWN\nDAJCA\nDAK958250000  \nDCF00/00/0000NNNAN/ANFD/YY\nDCGUSA\nDAW180\nDCK0000000000000000000\nDDB08292017\r";

/// The edges the Rust branches on, by hand.
fn edges() -> Vec<Case> {
    let mut v = vec![mrz(&TD3), mrz(&TD2), mrz(&TD1), aamva(US), mrz::<&str>(&[]), mrz(&[""])];
    // Each line of each zone cut and lengthened around its limits.
    for z in [&TD3[..], &TD2[..], &TD1[..]] {
        for k in 0..z.len() {
            for d in [-20i32, -4, -3, -1, 1, 2, 3] {
                let mut lines: Vec<String> = z.iter().map(|s| s.to_string()).collect();
                if d < 0 {
                    let n = (lines[k].len() as i32 + d) as usize;
                    lines[k].truncate(n);
                } else {
                    lines[k].push_str(&"<".repeat(d as usize));
                }
                v.push(mrz(&lines));
            }
        }
    }
    let td3 = |a: &str, b: &str| mrz(&[a, b]);
    let td1 = |a: &str| mrz(&[a, TD1[1], TD1[2]]);
    v.extend([
        td3("P<D<<ERIKSSON<<ANNA<<<<<<<<<<<<<<<<<<<<<<<<<", TD3[1]),
        td3("V<USAERIKSSON<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<", TD3[1]),
        td3("P<UTOERIKSSON<ANNA<MARIA", TD3[1]),
        td3("X<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", TD3[1]),
        td3("P<UTO<<ANNA<<BT<<MARIA<<<<<<<<<<<<<<<<<<<<<<", TD3[1]),
        td3("p<uto eriksson ‹‹anna 〈maria«([{<<<<<<<<<<<<", TD3[1]),
        td3(TD3[0], "L898902C36UTO7408123F1204159ZE184226B<<<<<10"),
        td3(TD3[0], "L898902C36UTO<<<<<<<F1204159ZE184226B<<<<<10"),
        td3(TD3[0], "L898902C36UTO7413122F1204159ZE184226B<<<<<10"),
        td3(TD3[0], "L898902C36UTO74O8I22F12O4IS9ZE184226B<<<<<10"),
        td3(TD3[0], "L8989O2C36UTO7408122F1204159ZE184226B<<<<<10"),
        td3(TD3[0], "L898902C3GUTO7408122F1204159ZE184226B<<<<<10"),
        td3(TD3[0], "L898902C36UTO7408122F<<<<<<<ZE184226B<<<<<10"),
        td3(TD3[0], "<<<<<<<<<<UTO7408122F1204159ZE184226B<<<<<10"),
        td1("I<UTOD23145890<734<<<<<<<<<<<<"),
        td1("I<UTOD23145890<<<<<<<<<<<<<<<<"),
        td1("I<UTOD23145890<7<<<<<<<<<<<<<<"),
        mrz(&[TD1[0], TD1[1], "ERIKSSONANNAMARIAERIKSSONANNAA"]),
        mrz(&["P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", TD3[0], TD3[1]]),
    ]);
    let code = |s: &str| aamva(&format!("ANSI 636014DL{s}"));
    v.extend([
        aamva(""),
        aamva("@"),
        aamva("WIFI:S:x;;"),
        aamva("AAMVA DLDAQ1"),
        aamva("AAMVADAQ1"),
        aamva("AAMVA\nDAQ1"),
        aamva("AAMVA DLDLDAQ1"),
        aamva("AAMVA IDDAQ1 DLDAQ2"),
        aamva("AAMVA DLDAQ"),
        aamva("AAMVA DLDAQ12\nDAQ3"),
        aamva("0123456789012345678901234567890123456789ANSI DLDAQ1"),
        aamva("012345678901234567890123456789012345678éANSI DLDAQ1"),
        aamva("ANSI 34567890123456789012345678901234567é DLDAQ1"),
        aamva("ANSI 636014\nD°AB\n°DAQ1\nDA°\nDAQ°"),
        code("DAQ1\nDAQ2\nDCSNONE\nDACnOnE"),
        code("DAQ  \nDAQ2"),
        code("DAQ1\nDAA"),
        code("DAQ1\nDAADOE"),
        code("DAQ1\nDAADOE,JOHN,,PAUL,GEORGE,"),
        code("DAQ1\nDAA,JOHN"),
        code("DAQ1\nDCSDOE\nDAADOE,JOHN"),
        code("DAQ1\nDCSDOE\nDCTJANE,Q\nDADX"),
        code("DAQ1\nDCSDOE\nDACJO\nDCTJANE"),
        code("DAQ1\nDCSΟΔΥΣΣΕΥΣ ΑΣ' Σ ΑΣ'Α\nDACİPEK ǅAK ﬁN ßA"),
        code("DAQ1\u{1e}DBA02302030\u{1e}DBB13011990\rDBD19901301"),
        code("DAQ1\nDBA18991231\nDBB12312199\nDBD12312200"),
        code("DAQ1\nDBA20202020\nDBB00000000\nDBD1231-2020"),
        code("DAQ1\nDAJCA"),
        code("DAQ1\nDCGUSA"),
        code("DAQ\u{a0}1\u{2003}\nDAJ\u{3000}CA\u{85}"),
    ]);
    let front = |l: &[&str]| printed::<_, &str>(l, &[]);
    v.extend([
        front(&[]),
        front(&["", "  \u{a0}"]),
        front(&["NEW SOUTH WALES", "DRIVER LICENCE", "JANE", "CITIZEN", "1 SAMPLE ST", "SYDNEY NSW 2000", "Licence No. 12345678", "Date of Birth 01 JAN 1990", "Expiry Date 14 MAR 2029", "Class C"]),
        front(&["DRIVER LICENCE Victoria Australia", "JOHN SAMPLE", "LICENCE EXPIRY  DATE OF BIRTH", "20-05-2027  03-07-1985", "LICENCE NO.", "012345678"]),
        front(&["VISA", "4111 1111 1111 1111", "12/29"]),
        front(&["DRIVER LICENCE"]),
        front(&["DRIVER LICENCE", "VIGTORIA AUSTRALIA", "LICENCE NO", "012345678", "BT", "SAMPLE", "1 MAIN RD", "SOMEWHERE VIC 3000", "LICENCE EXPIRY", "DATE OF BIRTH", "01-02-2631(A) 03-04-1990", "LICENCE TYPE"]),
        front(&["NORTHERN TERRITORY OF AUSTRALIA", "DRIVER LICENCE", "SAMPLE", "3. LICENCENO 1234567 4 CLASS C", "02/03/1990", "04/05/2030", "LR", "MR", "3. LICENCE NUMBER", "13. CARD NUMBER", "13. 7654321"]),
        front(&["DRIVER LICENCE", "3. LICENDE NO 1234567 CLASS C"]),
        front(&["DRIVER LICENCE", "LICENCE NO 1234567", "LR", "MR"]),
        front(&["DRIVER LICENCE", "éLICENDE NO 1234567"]),
        front(&["DRIVER LICENCE", "°LICENDE NO 1234567"]),
        front(&["DRIVER LICENCE", "LICENCE NO 1234ß\u{a0}56789"]),
        front(&["DRIVER LICENCE", "31/12/2014"]),
        front(&["DRIVER LICENCE", "01/01/2015"]),
        front(&["DRIVER LICENCE", "01/01/1990", "01/01/1990"]),
        front(&["DRIVER LICENCE", "01/01/1990", "EXPIRY 01/01/1990", "ISSUED 2020-02-03"]),
        front(&["DRIVER LICENCE", "LIC NO AJ 12345", "EXP 5 May 2031"]),
        printed(&["medicare", "1234 56789 0", "I SAM PLE", "VALID TO 05/2030"], &["This Medicare card"]),
        front(&["medicare", "1234 56789 0", "12 SAM PLE", "SAM"]),
        front(&["medicare", "1234567890", "| A B", "2 O'NEIL-X"]),
        front(&["medicare", "3 SAM PLE", "VALID TO 02/2100"]),
        front(&["medicare", "3 SAM PLE"]),
        front(&["HEALTH CARE CARD", "SAM SAMPLE", "CRN 123 456 789A", "VALID TO 02/28"]),
        front(&["CRN 12345"]),
        front(&["CRN 123456"]),
        front(&["CRN 12345678901234567890"]),
        front(&["CRN 123456789012345678901"]),
        front(&["CARD NO 4242 4242 4242 4242"]),
        front(&["CARD NO 4242 4242 4242 4243"]),
        front(&["VALID TO 13/2030", "EXP 00/30", "EXPIRES +2/30"]),
        front(&["VALID TO 2/00", "VALID TO 02/1899"]),
        front(&["VALID TO 04-24 X"]),
        printed(&["DRIVER LICENCE", "LICENCE NO 1234567", "01/02/2030"], &["RANDOM WORDS"]),
        front(&["ANN", "BO CY DI EM", "CARD NO 123456"]),
        front(&["ANN MO", "BO CY", "CARD NO 123456", "QUEENSLAND"]),
        front(&["SEP", "CARDS", "LEE", "NO 123456", "SOUTH WA 6000"]),
    ]);
    // Input the seam refuses.
    let raw = |op, args: &[&[u8]]| Case { op, args: args.iter().map(|a| a.to_vec()).collect() };
    v.extend([
        raw("mrz", &[b"", &NOW.to_le_bytes()]),
        raw("mrz", &[b"\x01\0\0", &NOW.to_le_bytes()]),
        raw("mrz", &[b"\xff\xff\xff\xff", &NOW.to_le_bytes()]),
        raw("mrz", &[b"\0\0\0\0x", &NOW.to_le_bytes()]),
        raw("mrz", &[b"\x01\0\0\0\x01\0\0\0\xff", &NOW.to_le_bytes()]),
        raw("mrz", &[b"\x01\0\0\0\xff\xff\xff\xffab", &NOW.to_le_bytes()]),
        raw("aamva", &[b"ANSI DLDAQ1\xc3"]),
        raw("printed", &[b"\0\0\0\0", b""]),
        raw("printed", &[b"", b"\0\0\0\0"]),
    ]);
    v
}

/// A passport's second line, every check digit right.
pub fn td3_line(number: &str, born: &str, until: &str, optional: &str) -> String {
    let with = |f: String| format!("{f}{}", check(&f));
    let (number, optional) = (with(pad(number, 9)), with(pad(optional, 14)));
    let (born, until) = (with(born.into()), with(until.into()));
    let all = check(&format!("{number}{born}{until}{optional}"));
    format!("{number}UTO{born}F{until}{optional}{all}")
}

/// The inputs that showed each issue fixed (blood/idscan/HARDENING.md), and
/// both sides of each edge of the fix.
fn hardened() -> Vec<Case> {
    let mut v = Vec::new();
    let td3 = |l: &str, now| mrz_at(&[TD3[0], l], now);
    // Letters beyond ASCII after a marker.
    for s in ["DL00410288DLDCSMUÑOZ\nDAQ1234", "DLDAQÑ12345", "ÑDLÑDLDAQ1234ÑÑ", "\u{1f600}DL\u{1f600}DAQ1"] {
        v.push(aamva(&format!("ANSI 636014{s}\n")));
    }
    // Days that are not in the calendar, and their neighbours.
    for (y, m, d) in [
        (2030, 2, 28), (2030, 2, 30), (2027, 2, 29), (2028, 2, 29), (1900, 2, 29), (2000, 2, 29),
        (2100, 2, 29), (2030, 4, 30), (2030, 4, 31), (2030, 12, 31), (2030, 12, 32), (2030, 0, 1), (2030, 13, 1),
    ] {
        v.push(aamva(&format!("ANSI DLDAQ1\nDBA{m:02}{d:02}{y}\nDBB{y}{m:02}{d:02}")));
        v.push(printed::<_, &str>(&["LICENCE NO 12345".into(), format!("EXPIRY {d:02}/{m:02}/{y}")], &[]));
        if y >= 2000 {
            let date = format!("{:02}{m:02}{d:02}", y % 100);
            v.push(td3(&td3_line("L898902C3", "740812", &date, ""), NOW));
            v.push(td3(&td3_line("L898902C3", &date, "300228", ""), 4_102_444_800));
        }
    }
    // Each two-digit year, as a birth date and as an expiry.
    for y in 0..100 {
        v.push(td3(&td3_line("L898902C3", &format!("{y:02}0615"), &format!("{y:02}1231"), "X"), NOW));
    }
    // Today, tomorrow and the ends of the year, on each side of midnight.
    for (born, until) in [("261224", "761231"), ("261225", "770101"), ("270101", "770102"), ("000229", "991231")] {
        for now in [NOW - 1, NOW, NOW + 86_399, NOW + 86_400, 1_798_761_599, 1_798_761_600, 0, u64::MAX] {
            v.push(td3(&td3_line("L898902C3", born, until, ""), now));
        }
    }
    // Each check digit wrong, the last ones too; an empty optional field's as a filler.
    for l in [
        "L898902C46UTO7408122F1204159ZE184226B<<<<<10", "L898902C36UTO7408123F1204159ZE184226B<<<<<10",
        "L898902C36UTO7408122F1204158ZE184226B<<<<<10", "L898902C36UTO7408122F1204159ZE184226B<<<<<20",
        "L898902C36UTO7408122F1204159ZE184226B<<<<<11", "L898902C36UTO7408122F1204159<<<<<<<<<<<<<<<6",
        "L898902C36UTO7408122F1204159<<<<<<<<<<<<<<06", "L898902C36UTO7408122F1204159ZE184226B<<<<10",
        "L898902C36UTO7408122F1204159ZE184226B<<<<<<<10", "L898902C36UTO7408122F1204159ZE184226B<<<<<",
    ] {
        v.push(td3(l, NOW));
    }
    // A misread number, alone, printed right, and printed as another.
    for (page, line) in [
        ("", "L8989O2C36"), ("L898902C3", "L8989O2C36"), ("(L898902C3).", "L8989O2C36"),
        ("L898902C4", "L8989O2C36"), ("1898902C3", "L898902C36"), ("L8989O2C3", "L898902C36"),
    ] {
        v.push(mrz(&[page, TD3[0], &format!("{line}{}", &TD3[1][10..])]));
    }
    // A number over nine characters on a TD2 card, and one cut to nine.
    for (number, more) in [("D23145890", "7349<<<"), ("D23145862", "<<<<<<<"), ("D23145890", "734012<")] {
        let l = format!("{number}<UTO7408122F1204159{more}");
        let all = check(&format!("{}{}{}", &l[..10], &l[13..20], &l[21..]));
        v.push(mrz(&[TD2[0], &format!("{l}{all}")]));
    }
    // A marker's letters in a value, one name, a letter across byte 40, too much text.
    for s in [
        "DL00410288DLDCSDAVIDDEAN\nDACJO\nDAQ1", "DLDAQX1IDDAB", "DLDAQ1\nDCSHANSIDDOE\nDACJO",
        "DLDAQ1\nDCSSUKARNO\nDACNONE", "DLDAQ1\nDCSNONE\nDACSUKARNO", "99DL-1+999IDDAQ1",
    ] {
        v.push(aamva(&format!("ANSI 636014090102{s}\n")));
    }
    v.push(aamva("@\n\u{1e}\rANSI 636014090002DL00310278DLDCSABCÉ\nDAQ1234\n"));
    for n in [8_191, 8_192, 8_193] {
        let s = "ANSI DLDAQ1\nDAG";
        v.push(aamva(&format!("{s}{}", "x".repeat(n - s.len()))));
    }
    // An issue date that was read as a birth date.
    for first in ["ISSUED 01/02/2020", "01/02/2015", "31/01/2015", "03/04/1990"] {
        v.push(printed::<_, &str>(&["LICENCE", first, "EXPIRY 01/02/2030"], &[]));
    }
    v
}

/// The vectors' inputs: the edges, what the hardening fixed, then random
/// ones to 720.
pub fn vector_cases() -> Vec<Case> {
    let mut v: Vec<Case> = edges();
    v.extend(hardened());
    v.extend(random_cases(0x1D5C_A900, 2_000));
    v.truncate(720);
    v
}
