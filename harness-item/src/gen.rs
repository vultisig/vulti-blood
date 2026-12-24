//! The cases: fixed ones for every edge item.rs, serde and Rust's text
//! functions branch on, and random ones. All values are made up.

use crate::{arity, OPS};
use vb_kit::{Frame, Rng};
use vulti_core::item;

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Case {
    pub op: &'static str,
    pub args: Vec<Vec<u8>>,
}

fn case(op: &'static str, args: &[&[u8]]) -> Case {
    Case { op, args: args.iter().map(|a| a.to_vec()).collect() }
}

fn ids(list: &[&str]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(list.len() as u32);
    for s in list {
        f.str(s);
    }
    f.into_vec()
}

/// An item's plain JSON.
pub fn plain(kind: &str, title: &str, fields: &[(&str, &str)]) -> String {
    let f: std::collections::BTreeMap<_, _> = fields.iter().copied().collect();
    serde_json::json!({"kind": kind, "title": title, "fields": f}).to_string()
}

/// The operations on one item and nothing else.
const ON_ITEM: [&str; 8] =
    ["json", "photos", "id_name", "photo_label", "display_title", "auto_title", "search_text", "wifi_qr"];

// ------------------------------------------------------------ fixed cases

/// Titles and values worth trying everywhere.
const TEXTS: &[&str] = &[
    "",
    " ",
    "\u{a0}\u{3000}\t\u{2028}",
    "\u{200b}x\u{200b}", // zero width space: not whitespace
    "\u{85} next line \u{85}",
    "Home",
    "cafe\u{301} CAFE\u{301} É",
    "שלום עולם",
    "\u{202e}مرحبا\u{202c} ABC",
    "ΟΔΟΣ ΣΑΣ Σ ΑΣ.Α Α\u{301}Σ\u{301} ΑΣ\u{301}Α 'Σ' 1Σ",
    "İstanbul IĞDIR ıI",
    "STRASSE ẞ ß ŉ",
    "Ǆ ǅ ǆ Ω K Å",
    "𐐀𐐨 𞤀 😀🔑",
    "a,b;c:d\\e\"f",
    "line\r\nbreak\0\u{1f}\u{7f}",
    "\u{feff}bom",
];

/// JSON serde takes or refuses, for `json`.
fn json_edges() -> Vec<Vec<u8>> {
    let mut v: Vec<Vec<u8>> = [
        r#"{"kind":"note"}"#,
        r#" { "kind" : "note" , "title" : "" , "fields" : { } , "folder" : "" } "#,
        "\n\t\r{\"kind\":\"note\"}\r\t\n",
        r#"{"folder":"F","fields":{"b":"2","a":"1"},"title":"T","kind":"card"}"#,
        r#"{"kind":""}"#,
        r#"{}"#,
        r#"[]"#,
        r#"["note"]"#,
        r#"["note","T"]"#,
        r#"["note","T",{"a":"1"}]"#,
        r#"["note","T",{"a":"1"},"F"]"#,
        r#"["note","T",{"a":"1"},"F",1]"#,
        r#"["note","T",{"a":"1"},"F",]"#,
        r#"["note",null]"#,
        r#"["note","T",[]]"#,
        r#"[1]"#,
        r#"null"#,
        r#""note""#,
        r#"1"#,
        r#"true"#,
        "",
        " ",
        r#"{"title":"T"}"#,
        r#"{"kind":null}"#,
        r#"{"kind":1}"#,
        r#"{"kind":["note"]}"#,
        r#"{"kind":"note","title":null}"#,
        r#"{"kind":"note","fields":null}"#,
        r#"{"kind":"note","fields":[]}"#,
        r#"{"kind":"note","fields":{"a":null}}"#,
        r#"{"kind":"note","fields":{"a":1}}"#,
        r#"{"kind":"note","fields":{"a":{"b":"c"}}}"#,
        r#"{"kind":"note","folder":7}"#,
        r#"{"kind":"note","kind":"note"}"#,
        r#"{"kind":"note","title":"a","title":"b"}"#,
        r#"{"kind":"note","fields":{},"fields":{}}"#,
        r#"{"kind":"note","folder":"a","folder":"a"}"#,
        r#"{"kind":"note","\u0074itle":"escaped name"}"#,
        r#"{"kind":"note","\u0074itle":"a","title":"b"}"#,
        r#"{"Kind":"note"}"#,
        r#"{"Kind":"x","kind":"note"}"#,
        r#"{"kind":"note","fields":{"a":"1","a":"2","\u0061":"3"}}"#,
        r#"{"kind":"note","fields":{"":"empty name","ä":"1","Z":"2","z":"3","\ud83d\ude00":"4","ﬀ":"5"}}"#,
        r#"{"kind":"note","later":1,"later":2}"#,
        r#"{"kind":"note","later":[1,-0,1e5,1.5E-3,1e999,-1e999,true,false,null,{"a":[{}]},""]}"#,
        r#"{"kind":"note","later":123456789012345678901234567890}"#,
        r#"{"kind":"note","later":01}"#,
        r#"{"kind":"note","later":1.}"#,
        r#"{"kind":"note","later":.5}"#,
        r#"{"kind":"note","later":+1}"#,
        r#"{"kind":"note","later":-}"#,
        r#"{"kind":"note","later":1e}"#,
        r#"{"kind":"note","later":NaN}"#,
        r#"{"kind":"note","later":tru}"#,
        r#"{"kind":"note","later":[1,]}"#,
        r#"{"kind":"note","later":{"a":1,}}"#,
        r#"{"kind":"note","later":{a:1}}"#,
        r#"{"kind":"note","later":[}"#,
        r#"{"kind":"note",}"#,
        r#"{"kind":"note"} x"#,
        r#"{"kind":"note"}{}"#,
        r#"{"kind":"note""#,
        r#"{"kind":"note"#,
        r#"{"kind" "note"}"#,
        r#"{'kind':'note'}"#,
        r#"{"kind":"note"/**/}"#,
        // Escapes, in names and values read and in those skipped.
        r#"{"kind":"\"\\\/\b\f\n\r\t\u0000\u001f\u007f\u00e9\uD83D\uDE00\u2028"}"#,
        r#"{"kind":"\x"}"#,
        r#"{"kind":"\u12"}"#,
        r#"{"kind":"\u12G4"}"#,
        r#"{"kind":"\ud800"}"#,
        r#"{"kind":"\udc00"}"#,
        r#"{"kind":"\ud800\ud800"}"#,
        r#"{"kind":"\ud800x"}"#,
        r#"{"kind":"\ud800\n"}"#,
        r#"{"kind":"note","title":"\udfff"}"#,
        r#"{"kind":"note","fields":{"a":"\ud800"}}"#,
        r#"{"kind":"note","fields":{"\ud800":"a"}}"#,
        r#"{"kind":"note","later":"\ud800"}"#,
        r#"{"kind":"note","later":"\udc00\ud800"}"#,
        r#"{ "later" : [ "\ud800" , { "\udc00" : 1 } ] , "a\\\"}{" : { } , "kind" : "note" }"#,
        r#"{"later":"\ud800","kind":"\ud800"}"#,
        r#"{"later":"\ud800","fields":{"a":"\ud800"},"kind":"note"}"#,
        r#"{"\ud800":1,"kind":"note"}"#,
        r#"{"\ufffd":"\ud800","kind":"note"}"#,
        r#"{"later":"\u12","kind":"note"}"#,
        r#"{"later":"\q","kind":"note"}"#,
        "{\"kind\":\"a\nb\"}",
        "{\"kind\":\"note\",\"later\":\"a\nb\"}",
        "{\"kind\":\"note\",\"later\":\"a\u{1f}b\"}",
        "{\"kind\":\"a\u{7f}b\"}",
        "\u{feff}{\"kind\":\"note\"}",
        "\u{a0}{\"kind\":\"note\"}",
        "\u{c}{\"kind\":\"note\"}",
    ]
    .iter()
    .map(|s| s.as_bytes().to_vec())
    .collect();
    // Not UTF-8, in a value read, in one skipped, in a name.
    v.push(b"{\"kind\":\"\xff\"}".to_vec());
    v.push(b"{\"kind\":\"note\",\"later\":\"\xc3\"}".to_vec());
    v.push(b"{\"kind\":\"note\",\"\xed\xa0\x80\":1}".to_vec());
    // Nesting, around the depth serde stops at for values it reads.
    for depth in [1usize, 126, 127, 128, 129, 300, 5_000] {
        v.push(format!(r#"{{"later":{}{},"kind":"note"}}"#, "[".repeat(depth), "]".repeat(depth)).into());
        v.push(format!(r#"{{"later":{}1{},"kind":"note"}}"#, r#"{"a":"#.repeat(depth), "}".repeat(depth)).into());
    }
    v.push(format!(r#"{{"later":{},"kind":"note"}}"#, "[".repeat(200)).into());
    // Very long values, across the sizes a reader may treat apart.
    for n in [22usize, 23, 24, 63, 64, 65, 4_095, 70_000] {
        v.push(plain("note", &"é".repeat(n), &[("a", &"x\n".repeat(n))]).into());
    }
    v
}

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

/// The fixed cases. Every operation is among them.
pub fn edge_cases() -> Vec<Case> {
    let mut v = vec![case("kinds", &[]), case("constants", &[])];
    for k in ["card", "identity", "wifi", "note", "secret", "ssh", "", "Card", "card ", "bank", "carte\u{301}"] {
        v.push(case("kind", &[k.as_bytes()]));
    }
    v.push(case("kind", &[b"\xff"]));
    for n in NUMBERS {
        v.push(case("card_network", &[n.as_bytes()]));
        v.push(case("display_title", &[plain("card", "", &[("number", n), ("issuer", " ANZ ")]).as_bytes()]));
    }
    v.push(case("card_network", &[b"4\xff"]));
    for j in json_edges() {
        v.push(case("json", &[&j]));
    }
    for t in TEXTS {
        let j = plain("wifi", t, &[("ssid", t), ("password", t)]);
        for op in ["json", "display_title", "search_text", "wifi_qr"] {
            v.push(case(op, &[j.as_bytes()]));
        }
        let id = plain("identity", t, &[("name", t), ("document", t), ("issuer", t), ("photos", t)]);
        for op in ["id_name", "photo_label", "photos", "search_text"] {
            v.push(case(op, &[id.as_bytes()]));
        }
        v.push(case("with_photos", &[id.as_bytes(), &ids(&[t, "b"])]));
        v.push(case("from_wifi_qr", &[format!("WIFI:S:{t};P:{t};;").as_bytes()]));
    }
    for k in SSH_KEYS {
        v.push(case("auto_title", &[plain("ssh", "", &[("public_key", k)]).as_bytes()]));
    }
    for t in ["", " ", " API key ", "Private key"] {
        let j = plain("secret", "", &[("type", t), ("public", " pub "), ("secret", "s3cr3t")]);
        for op in ["auto_title", "search_text"] {
            v.push(case(op, &[j.as_bytes()]));
        }
    }
    for network in ["", " ", "Amex", " Other "] {
        for n in ["4111 111", "4111 1111", "9999 9999 9"] {
            let j = plain("card", "", &[("network", network), ("number", n), ("issuer", "ANZ")]);
            for op in ["display_title", "search_text"] {
                v.push(case(op, &[j.as_bytes()]));
            }
        }
    }
    for q in QRS {
        v.push(case("from_wifi_qr", &[q.as_bytes()]));
    }
    v.push(case("from_wifi_qr", &[b"WIFI:S:\xff;;"]));
    // Every kind, empty and with each of its fields alone.
    for k in item::kinds() {
        for op in ON_ITEM {
            v.push(case(op, &[plain(k.kind, "", &[]).as_bytes()]));
        }
        for f in k.fields {
            let j = plain(k.kind, "", &[(f.key, " One, Two ")]);
            for op in ["auto_title", "search_text", "photo_label"] {
                v.push(case(op, &[j.as_bytes()]));
            }
            v.push(case("field", &[j.as_bytes(), f.key.as_bytes()]));
        }
    }
    let id = plain("identity", "P", &[("photos", "a,, b ,c"), ("number", "X1")]);
    v.push(case("photos", &[id.as_bytes()]));
    for (key, _) in [("photos", 0), ("number", 0), ("none", 0), ("", 0)] {
        v.push(case("field", &[id.as_bytes(), key.as_bytes()]));
    }
    v.push(case("field", &[id.as_bytes(), b"\xff"]));
    for l in [&[][..], &["a"], &["a", " ", "b"], &["x,y", "z"], &[" ", ""], &[" a ", "\u{a0}b\u{a0}"]] {
        v.push(case("with_photos", &[id.as_bytes(), &ids(l)]));
    }
    // Damaged lists: empty, short, trailing bytes, not UTF-8, a huge count.
    let whole = ids(&["a", "bc"]);
    let bad: [&[u8]; 6] = [
        b"",
        &whole[..whole.len() - 1],
        &[&whole[..], b"x"].concat(),
        b"\x01\0\0\0\x01\0\0\0\xff",
        b"\xff\xff\xff\xff",
        b"\x01\0\0\0\xff\xff\xff\xffab",
    ];
    for b in bad {
        v.push(case("with_photos", &[id.as_bytes(), b]));
    }
    v
}

// ----------------------------------------------------------- random cases

const WORDS: &[&str] = &[
    "Visa", "ANZ", "Passport", "Home 5G", "Driver's licence", "NT, AUS", "cafe\u{301}", "ÉCOLE", "שלום", "مرحبا",
    "ΟΔΟΣ", "ΑΣ\u{301}", "İzmir", "ẞ", "中文", "😀", "\u{202e}x\u{202c}", "Private key", "a;b", "c\\d", "\"q\"",
];
const SPACES: &[&str] = &[" ", " ", " ", "  ", "\t", "\n", "\u{a0}", "\u{3000}", "\u{2009}", ",", ", "];

/// Characters the casing rules treat apart, dense enough to meet.
const CASING: &[char] = &[
    'Σ', 'Σ', 'Σ', 'σ', 'ς', 'A', 'b', 'İ', 'ß', 'ẞ', '\u{301}', '.', '\'', ':', '1', ' ', '\u{ad}', '\u{345}', 'ª',
    'ʰ', 'Ω', '中', '𐐀', '\u{200d}', 'ǅ',
];

fn value(rng: &mut Rng) -> String {
    match rng.below(12) {
        0 => String::new(),
        1 => rng.pick(SPACES).to_string(),
        2 => {
            let n = rng.below(40) as usize;
            rng.text(n)
        }
        3 => (0..rng.below(14)).map(|_| *rng.pick(CASING)).collect(),
        4 => {
            // Any character at all.
            (0..rng.below(20)).filter_map(|_| char::from_u32(rng.below(0x11_0000) as u32)).collect()
        }
        5 if rng.chance(1, 6) => {
            let n = rng.range(100, 20_000) as usize;
            rng.text(n)
        }
        6 => rng.pick(TEXTS).to_string(),
        _ => {
            let mut s = String::new();
            for i in 0..rng.range(1, 5) {
                if i > 0 || rng.chance(1, 8) {
                    s += *rng.pick(SPACES);
                }
                s += *rng.pick(WORDS);
            }
            s
        }
    }
}

fn number(rng: &mut Rng) -> String {
    if rng.chance(1, 5) {
        return rng.pick(NUMBERS).to_string();
    }
    let mut d = match rng.below(3) {
        0 => rng.range(0, 10_000).to_string(),
        _ => rng.pick(&["4", "51", "2221", "34", "6011", "62", "3528", "300", "3095", "36", "38", "81"]).to_string(),
    };
    let len = *rng.pick(&[3usize, 4, 12, 14, 15, 16, 19]);
    while d.len() < len {
        d.push((b'0' + rng.below(10) as u8) as char);
    }
    let sep = *rng.pick(&["", " ", "-", "\u{a0}"]);
    let mut s = String::new();
    for (i, c) in d.chars().enumerate() {
        if i > 0 && i % 4 == 0 {
            s += sep;
        }
        s.push(c);
    }
    s
}

fn field_value(rng: &mut Rng, key: &str) -> String {
    match key {
        "number" if rng.chance(4, 5) => number(rng),
        "public_key" if rng.chance(2, 3) => {
            let kind = *rng.pick(SSH_KEYS);
            format!("{kind} {}", value(rng))
        }
        "network" if rng.chance(1, 2) => rng.pick(item::CARD_NETWORKS).to_string(),
        "photos" => (0..rng.below(5)).map(|_| value(rng)).collect::<Vec<_>>().join(","),
        _ => value(rng),
    }
}

/// `s` as a JSON string, some characters escaped that need not be.
fn quoted(rng: &mut Rng, s: &str) -> String {
    if rng.chance(3, 4) {
        return serde_json::to_string(s).unwrap();
    }
    let mut o = String::from("\"");
    for c in s.chars() {
        if c == '/' && rng.chance(1, 2) {
            o += "\\/";
        } else if (c as u32) < 32 || c == '"' || c == '\\' || rng.chance(1, 4) {
            for u in c.encode_utf16(&mut [0; 2]) {
                o += &if rng.chance(1, 2) { format!("\\u{u:04x}") } else { format!("\\u{u:04X}") };
            }
        } else {
            o.push(c);
        }
    }
    o + "\""
}

/// A value serde skips: any JSON, with what only a skipped one may hold.
fn junk(rng: &mut Rng, depth: u32) -> String {
    match rng.below(if depth > 3 { 7 } else { 10 }) {
        0 => rng.pick(&["null", "true", "false"]).to_string(),
        1 => rng.pick(&["0", "-1", "1e400", "-0.0", "18446744073709551616", "1.5e-9", "1E+2"]).to_string(),
        2 => rng.pick(&["\"\\ud800\"", "\"\\udc00x\"", "\"\\\\\\\"\"", "\"}\"", "\"{\"", "\",\""]).to_string(),
        3 => {
            let n = rng.range(100, 400) as usize;
            "[".repeat(n) + &"]".repeat(n)
        }
        4..=6 => {
            let v = value(rng);
            quoted(rng, &v)
        }
        7 | 8 => {
            let l: Vec<_> = (0..rng.below(4)).map(|_| junk(rng, depth + 1)).collect();
            format!("[{}]", l.join(","))
        }
        _ => {
            let l: Vec<_> = (0..rng.below(4))
                .map(|_| format!("{}:{}", quoted(rng, "kind"), junk(rng, depth + 1)))
                .collect();
            format!("{{{}}}", l.join(" , "))
        }
    }
}

fn members(rng: &mut Rng, l: Vec<(String, String)>) -> String {
    let ws = |rng: &mut Rng| if rng.chance(1, 10) { *rng.pick(&[" ", "\n", "\t ", "\r\n"]) } else { "" };
    let mut o = String::from("{");
    for (i, (k, v)) in l.into_iter().enumerate() {
        if i > 0 {
            o.push(',');
        }
        o += ws(rng);
        o += &quoted(rng, &k);
        o += ws(rng);
        o.push(':');
        o += ws(rng);
        o += &v;
        o += ws(rng);
    }
    o + "}"
}

/// An item's JSON: any kind, fields missing, extra and repeated, names in
/// any order, unknown ones among them; about one in six damaged or wrong.
pub fn item_json(rng: &mut Rng) -> Vec<u8> {
    let kinds = item::kinds();
    let known = rng.pick(kinds);
    let kind = match rng.below(12) {
        0 => rng.pick(&["bank", "", "Card", "card "]).to_string(),
        1 => value(rng),
        _ => known.kind.to_string(),
    };
    let mut fields: Vec<(String, String)> = Vec::new();
    for f in known.fields {
        for _ in 0..*rng.pick(&[0, 1, 1, 1, 1, 1, 2]) {
            fields.push((f.key.to_string(), field_value(rng, f.key)));
        }
    }
    for _ in 0..rng.below(4) {
        let k = match rng.below(4) {
            0 => value(rng),
            _ => rng.pick(&["photos", "type", "security", "iban", "ssid", "number", "public_key"]).to_string(),
        };
        let v = field_value(rng, &k);
        fields.push((k, v));
    }
    shuffle(rng, &mut fields);
    let mut fields: Vec<(String, String)> = fields.into_iter().map(|(k, v)| (k, quoted(rng, &v))).collect();
    if rng.chance(1, 60) {
        fields.push(("a".into(), rng.pick(&["null", "1", "{}", "\"\\ud800\""]).to_string()));
    }
    let fields = members(rng, fields);
    let title = if rng.chance(1, 2) { String::new() } else { value(rng) };
    let (kind, title) = (quoted(rng, &kind), quoted(rng, &title));
    let folder = {
        let v = value(rng);
        quoted(rng, &v)
    };
    let mut j = if rng.chance(1, 25) {
        let all = [kind, title, fields, folder, "1".into()];
        format!("[{}]", all[..rng.range(0, 6) as usize].join(","))
    } else {
        let mut l = vec![("kind".to_string(), kind)];
        if rng.chance(5, 6) {
            l.push(("title".into(), title));
        }
        if rng.chance(14, 15) {
            l.push(("fields".into(), fields));
        }
        if rng.chance(1, 4) {
            l.push(("folder".into(), folder));
        }
        if rng.chance(1, 4) {
            for _ in 0..rng.range(1, 3) {
                let k = if rng.chance(1, 3) { value(rng) } else { "later".into() };
                l.push((k, junk(rng, 0)));
            }
        }
        if rng.chance(1, 40) {
            let again = l[rng.below(l.len() as u64) as usize].clone();
            l.push(again);
        }
        shuffle(rng, &mut l);
        members(rng, l)
    }
    .into_bytes();
    if rng.chance(1, 12) {
        rng.damage(&mut j);
    }
    j
}

fn shuffle<T>(rng: &mut Rng, v: &mut [T]) {
    for i in (1..v.len()).rev() {
        v.swap(i, rng.below(i as u64 + 1) as usize);
    }
}

fn qr(rng: &mut Rng) -> Vec<u8> {
    let mut s = rng.pick(&["WIFI:", "WIFI:", "WIFI:", "wifi:", " WiFi:", "WIFI"]).to_string();
    for _ in 0..rng.range(1, 6) {
        s += rng.pick(&["S", "S", "P", "T", "H", "s", " p", "", "\\S"]);
        s += rng.pick(&[":", ":", ":", ":", ":", ""]);
        let v = match rng.below(4) {
            0 => rng.pick(&["WPA", "nopass", "NOPASS", "", "true"]).to_string(),
            _ => value(rng),
        };
        let quote = if rng.chance(1, 5) { "\"" } else { "" };
        s += quote;
        for c in v.chars() {
            if matches!(c, '\\' | ';' | ',' | ':' | '"') && rng.chance(4, 5) {
                s.push('\\');
            }
            s.push(c);
        }
        s += quote;
        s += rng.pick(&[";", ";", ";", ";", ";;", ""]);
    }
    let mut b = s.into_bytes();
    if rng.chance(1, 15) {
        rng.damage(&mut b);
    }
    b
}

/// One random case of one of the operations that take an input.
pub fn random_case(rng: &mut Rng) -> Case {
    let op = OPS[rng.range(2, OPS.len() as u64) as usize];
    let args: Vec<Vec<u8>> = match op {
        "kind" => vec![if rng.chance(1, 2) {
            rng.pick(item::kinds()).kind.into()
        } else {
            value(rng).into()
        }],
        "card_network" => vec![if rng.chance(9, 10) { number(rng) } else { value(rng) }.into()],
        "from_wifi_qr" => vec![qr(rng)],
        "field" => {
            let k = if rng.chance(1, 5) {
                value(rng)
            } else {
                rng.pick(&["number", "ssid", "photos", "issuer", "passphrase", "none"]).to_string()
            };
            vec![item_json(rng), k.into()]
        }
        "with_photos" => {
            let l: Vec<String> = (0..rng.below(5)).map(|_| value(rng)).collect();
            let mut b = ids(&l.iter().map(String::as_str).collect::<Vec<_>>());
            if rng.chance(1, 12) {
                rng.damage(&mut b);
            }
            vec![item_json(rng), b]
        }
        _ => vec![item_json(rng)],
    };
    assert_eq!(args.len(), arity(op));
    Case { op, args }
}

/// The vectors: the fixed cases, then 600 random ones.
pub fn cases() -> Vec<Case> {
    let mut v = edge_cases();
    let mut rng = Rng::new(0x17E3);
    v.extend((0..600).map(|_| random_case(&mut rng)));
    v
}

/// The timings' item: an ID with every field, a scan's photos, and a long
/// unknown field; or a card or key of ordinary size.
pub fn big_item() -> Vec<u8> {
    let photos: Vec<String> = (0..500).map(|i| format!("{:016x}", i * 0x9E37_79B9u64)).collect();
    let mut f = vec![
        ("document".to_string(), "Driver's licence".to_string()),
        ("name".into(), "Zoë Σπύρος ΠΑΠΑΔΟΠΟΥΛΟΣ".into()),
        ("birth".into(), "1990-01-01".into()),
        ("number".into(), "PA 1234567".into()),
        ("issuer".into(), "NT, AUS ".repeat(200)),
        ("photos".into(), photos.join(",")),
    ];
    for i in 0..200 {
        f.push((format!("field{i}"), "Some text, \"quoted\"\nand é wide. ".repeat(8)));
    }
    let f: Vec<(&str, &str)> = f.iter().map(|(a, b)| (a.as_str(), b.as_str())).collect();
    plain("identity", "", &f).into()
}
