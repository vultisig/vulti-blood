//! The vault's list: `EntryIndex`, `IndexPick`, and (part `hold`, which needs the library built
//! `--with list_hold`) what a session keeps of its lists, `entry_index` and the session's end.
//!
//! One index is asked many questions, as an app asks: its last search is part of its state.
//! Which cases there were is said on stderr, so that none of them can go missing unseen.

use crate::common::*;
use crate::entries::some_text;
use crate::slice::HOSTS;
use std::collections::{BTreeMap, HashMap};
use std::sync::{Arc, Mutex};
use vulti_ffi::*;

static SEEN: Mutex<BTreeMap<&'static str, u64>> = Mutex::new(BTreeMap::new());
fn seen(what: &'static str, is: bool) { *SEEN.lock().unwrap().entry(what).or_default() += is as u64; }

/// Alike, digraphs, invisible ones, right to left, emoji, both sides of U+FFFF, letters of their own.
const NASTY: [&str; 96] = [
    "é", "e\u{301}", "É", "Å", "\u{212B}", "K", "\u{212A}", "Ω", "\u{2126}", "ﬁ", "ſ", "а", "ı", "i", "İ", "i\u{307}", "ß", "ẞ", "SS", "ς", "σ", "Σ", "ΑΣ", "ας", "\u{1FBE}", "\u{345}", "µ", "μ", "한", "\u{1112}\u{1161}\u{11AB}",
    "ǆ", "ǅ", "Ǆ", "ᾳ", "ᾼ", "\u{200B}", "\u{FEFF}", "\u{200D}", "\u{200E}", "\u{AD}", "\u{202E}", "\u{3164}", "\u{A0}", "\u{2003}", "\u{85}", "\u{1C}", "\t", "\n", "\u{2028}", "\0", "\u{7F}", " ",
    "שלום", "مرحبا", "бАнк", "БАНК", "नमस्ते", "ธนาคาร", "銀行", "ギンコウ", "ｷﾞﾝｺｳ", "👨‍👩‍👧‍👦", "🇫🇷", "❤️", "\u{D7FF}", "\u{E000}", "\u{FFFD}", "\u{FFFF}", "\u{10000}", "\u{10400}", "\u{10428}", "\u{10FFFF}", "Ａ", "ａ", "Ｚ", "𝒜",
    "ª", "①", "½", "٣", "３", "𝟛", "Ⅷ", "ŉ", "ΐ", "ﬅ", "Ø", "Æ", "Đ", "ł", "'", ".", "/", "10", "9", "Zoë",
];
const PLAIN: [&str; 24] = ["bank", "Bank", "mail", "me", "anna", "Anna", "work", "Tax return", "2025", "photo", "a", "b", "ab", "abc", "Zoo", "1", "git", "github", "hub", "log", "login", "note", "x", "Übung"];

fn any(r: &mut Rng) -> String {
    loop {
        let c = match r.below(4) { 0 => r.below(0x300), 1 => 0x300 + r.below(0x2D00), 2 => 0x10000 + r.below(0x10000), _ => r.below(0x110000) };
        if let Some(c) = char::from_u32(c as u32) { return c.into(); }
    }
}

/// `nasty`: how many in eight parts are not what people type.
fn words(r: &mut Rng, nasty: u64) -> String {
    let mut s = String::new();
    for i in 0..1 + r.below(3) {
        if i > 0 { s += r.pick(&["", " ", "-", "."]); }
        s += &if r.below(8) < nasty { if r.chance(4) { any(r) } else { r.pick(&NASTY).to_string() } } else { r.pick(&PLAIN).to_string() };
    }
    if r.chance(12) { s = s.to_uppercase(); }
    if r.chance(40) { s = some_text(r); }
    if r.chance(400) { s = s.repeat(100); }
    s
}

const LABEL: [&str; 20] = ["", "", "", "work", "finance", "home", "other", "education", "Work", "Other", "Kids", "kids", "KIDS", "ΟΔΟΣ", "οδος", "οδοσ", "İ", "i̇", "straße", "\u{10000}b"];
const FOLDER: [&str; 16] = ["", "", "Taxes", "taxes", "TAXES", "Taxes/2025", "Taxes/2025/May", "taxes/2025", "Year 9", "Year 10", "a/b/c", "Taxes2", "Σ/ς", "ı", "I/i", "\u{200B}"];
const PHONE: [&str; 12] = ["+61 400 123 456", "0400123456", "(02) 9999-1234", "123", "1234", "٠١٢٣٤٥", "+1 (555) 010-9999", "", "12.34", "phone 5551234", "555 1234", "５５５１２３４"];
const MAIL: [&str; 9] = ["me@bank.com", "ME@Bank.com ", "me@bank.com\n", "ΑΣ@x.gr", "ας@x.gr", "ασ@x.gr", "", " ", "\u{10000}@x"];

fn host(r: &mut Rng, nasty: u64) -> String {
    match r.below(10) {
        0 => r.pick(&HOSTS).into(),
        1 => words(r, nasty),
        2 => format!("{}.okta.com", r.pick(&PLAIN).to_lowercase()),
        3 => format!("{}.{}.co.uk", r.pick(&["www", "login", "WWW"]), r.pick(&["bbc", "bank", "gov"])),
        4 => r.pick(&["www.gov.uk", "gov.uk", "www.com", "www.a b.com", "WWW.x_y.com", "www.nas", "10.0.0.1", "010.0.0.1", "1.2.3", ".bank.com", "bank.com..", " Bank.com.. ", "..", "[::1]", "www.пример.рф", "ПРИМЕР.рф", "\u{0}bank.com", "ΑΣ.gr", "ας.gr"]).into(),
        _ => format!("{}{}.com", r.pick(&["", "", "www.", "login.", "Beta."]), r.pick(&["bank", "github", "Mail", "zoo", "x1", "foreflight"])),
    }
}

fn item(r: &mut Rng, nasty: u64) -> Item {
    let kind = r.pick(&["card", "identity", "wifi", "note", "note", "note", "ssh", "secret", "new", ""]);
    let keys = ["number", "cvv", "expiry", "holder", "network", "issuer", "name", "document", "ssid", "password", "secret", "type", "public_key", "private_key", "photos", "new"];
    let mut fields: HashMap<String, String> = (0..r.below(6)).map(|_| (r.pick(&keys).to_string(), words(r, nasty))).collect();
    if r.chance(3) { fields.insert("number".into(), r.pick(&["4242 4242 4242 4242", "5555-5555-5555-4444", "1234", "３７８２"]).into()); }
    if r.chance(3) { fields.insert("type".into(), r.pick(&["Private key", "API key", " API key ", "api key", "Token"]).into()); }
    if r.chance(4) { fields.insert("public_key".into(), r.pick(&["ssh-ed25519 AAAA me@laptop", "ssh-rsa AAAA", "-----BEGIN"]).into()); }
    let title = match r.below(4) { 0 | 1 => words(r, nasty), 2 => String::new(), _ => r.pick(&[" ", "\u{200B}", "Card", "Note", "\n"]).into() };
    Item { kind: kind.into(), title, fields, folder: folder(r, nasty) }
}

fn folder(r: &mut Rng, nasty: u64) -> String { if r.chance(8) { format!("{}/{}", words(r, nasty), words(r, nasty)) } else { r.pick(&FOLDER).to_string() } }

/// When: few times, so that many are alike.
/// Close to each other, or apart in any of the eight bytes: rows are sorted by them byte for byte.
fn time(r: &mut Rng) -> u64 { match r.below(8) { 0 => u64::MAX, 1 => 0, 2 => r.next(), 3 => r.below(6) << (8 * r.below(8)), _ => 100 + r.below(6) } }

pub fn vault_of(r: &mut Rng, n: u64, nasty: u64, ids: u64) -> Vec<Entry> {
    let mut all: Vec<Entry> = (0..n).map(|_| {
        let mut e = Entry {
            id: match r.below(40) { 0 => String::new(), 1 => words(r, nasty), _ => format!("{:x}", mix(r.below(ids))) },
            host: host(r, nasty),
            username: match r.below(6) { 0 => String::new(), 1 => r.pick(&["me", "Me", "ME", " me", "anna", "ANNA", "Σ", "ς", "\u{200B}"]).into(), _ => words(r, nasty) },
            password: if r.chance(4) { String::new() } else { "p".into() },
            notes: words(r, nasty),
            created_at: time(r),
            updated_at: time(r),
            deleted: r.chance(15),
            retired_at: if r.chance(8) { time(r) } else { 0 },
            label: if r.chance(12) { words(r, nasty) } else { r.pick(&LABEL).to_string() },
            totp: r.chance(4).then(|| crate::slice::totp(r)),
            owner_code: r.chance(20),
            second_factor: r.chance(3).then(|| match r.below(7) {
                0 | 1 => SecondFactor { method: "email".into(), detail: if r.chance(3) { words(r, nasty) } else { r.pick(&MAIL).to_string() } },
                2..=4 => SecondFactor { method: "sms".into(), detail: r.pick(&PHONE).to_string() },
                5 => SecondFactor { method: r.pick(&["app", "key", "", "Email"]).into(), detail: r.pick(&PHONE).to_string() },
                _ => SecondFactor { method: "sms".into(), detail: format!("{}{}", r.pick(&[" ", "", "tel "]), r.pick(&PHONE)) },
            }),
            ..Entry::default()
        };
        match r.below(12) {
            0..=2 => e.file = Some(FileRef { label: words(r, nasty), name: format!("{}.pdf", words(r, nasty)), mime: "a/b".into(), size: 1, blob: "00".into(), key: "11".into(), folder: folder(r, nasty) }),
            3 | 4 => e.item = Some(item(r, nasty)),
            _ => {}
        }
        // Both, which no app writes.
        if r.chance(60) { e.item = Some(item(r, nasty)); }
        e
    }).collect();
    // Passkeys of their own, for the sites and usernames there are.
    for _ in 0..r.below(1 + n / 4) {
        let of = r.pick_of(&all).clone();
        let e = Entry {
            id: if r.chance(12) { of.id.clone() } else { format!("p{}", r.below(ids)) },
            host: of.host.clone(),
            username: match r.below(4) { 0 => of.username.to_ascii_uppercase(), 1 => r.pick(&["me", "anna"]).into(), _ => of.username.clone() },
            password: if r.chance(15) { "p".into() } else { String::new() },
            created_at: time(r), updated_at: time(r), retired_at: r.chance(10) as u64, deleted: r.chance(10), notes: "n".into(),
            passkey: Some(Passkey { rp_id: if r.chance(3) { host(r, 0) } else { of.host.clone() }, credential_id: vec![1], user_handle: vec![], user_name: "u".into(), user_display_name: "u".into(), private_key: vec![7; 32], created_at: 1 }),
            ..Entry::default()
        };
        let at = r.below(all.len() as u64 + 1) as usize;
        all.insert(at, e);
    }
    all
}

/// Every text of an entry that a search can be cut from.
fn texts(e: &Entry) -> Vec<&str> {
    let mut v = vec![e.host.as_str(), &e.username, &e.notes, &e.label, &e.id];
    if let Some(s) = &e.second_factor { v.push(&s.detail); }
    if let Some(f) = &e.file { v.extend([f.label.as_str(), &f.name, &f.folder]); }
    if let Some(i) = &e.item { v.extend([i.title.as_str(), &i.folder, &i.kind]); v.extend(i.fields.values().map(String::as_str)); }
    v
}

fn query(r: &mut Rng, all: &[Entry]) -> String {
    let mut s = match r.below(12) {
        0 => words(r, 3),
        1 => r.pick(&PHONE).to_string(),
        2 => r.pick(&["1234", "0400", "55 51 23", "555-1234", "+61(400)", "99991", "9999123", "123", "bank.", "bank.com", ".com", ".", "b", "www", "card", "note", "10.0", "me\u{0}", "\u{0}", "k\u{0}\u{0}"]).into(),
        _ if all.is_empty() => "bank".into(),
        _ => {
            let e = r.pick_of(all);
            let v = texts(e);
            // What is long and cut from is short enough to be found often.
            let c: Vec<char> = r.pick(&v).chars().take(60).collect();
            let from = r.below(c.len() as u64 + 1) as usize;
            c[from..].iter().take(1 + r.below(9) as usize).collect()
        }
    };
    match r.below(10) { 0 => s = s.to_uppercase(), 1 => s = s.to_lowercase(), 2 => s = format!("{}{s}{}", r.pick(&[" ", "\u{200B}", "\t"]), r.pick(&["", " "])), _ => {} }
    s
}

fn factor(f: F, x: &IndexFactor) -> F {
    match x {
        IndexFactor::Vulti => f.u8(0),
        IndexFactor::Email { address } => f.u8(1).s(address),
        IndexFactor::Number { digits } => f.u8(2).s(digits),
        IndexFactor::Other => f.u8(3),
        IndexFactor::None => f.u8(4),
    }
}

fn used_frame(mut f: F, used: &HashMap<String, u64>) -> F {
    f = f.u32(used.len() as u32);
    for (id, at) in used { f = f.s(id).u64(*at); }
    f
}

pub fn ask_frame(a: &IndexAsk) -> Vec<u8> {
    let f = F::default().s(&a.query).u8(a.sort as u8).u8(a.kind as u8).some(&a.factor, factor).some(&a.pill, |f, p| f.u8(*p as u8));
    used_frame(f, &a.used).0
}

fn numbers(f: F, all: &[u32]) -> F { all.iter().fold(f.u32(all.len() as u32), |f, n| f.u32(*n)) }

pub fn view_frame(v: &IndexView) -> Vec<u8> {
    let f = numbers(F::default().b(&v.rows).b(&v.recent).bit(v.long).s(&v.letters), &v.letter_lines).b(&v.lines);
    let f = v.sites.iter().fold(f.u32(v.sites.len() as u32), |f, s| f.u32(s.line).s(&s.shown).b(&s.logins));
    let f = v.groups.iter().fold(f.u32(v.groups.len() as u32), |f, g| f.s(&g.key).s(&g.name).u32(g.count));
    let f = v.held.iter().fold(numbers(f, &v.counts).u32(v.held.len() as u32), |f, h| f.bit(*h));
    f.bit(v.filter).u8(v.kind as u8).bit(v.retired).0
}

fn words_frame(w: &HashMap<String, String>) -> Vec<u8> { w.iter().fold(F::default().u32(w.len() as u32), |f, (a, b)| f.s(a).s(b)).0 }

fn app_words(r: &mut Rng) -> HashMap<String, String> {
    if r.chance(2) { return HashMap::new(); }
    ["Card", "ID", "Wi-Fi", "Note", "Secure note", "SSH key", "Secret key", "API key", "Private key", "Item", "Token"].iter().filter(|_| r.chance(2)).map(|w| (w.to_string(), "x".to_string())).collect::<HashMap<_, _>>()
        .into_keys().map(|k| { let v = ["Tarjeta", "Ünote", "Σημείωση", "カード", " z", ""][(mix(k.len() as u64) % 6) as usize]; (k, v.to_string()) }).collect()
}

const SORTS: [IndexSort; 6] = [IndexSort::Name, IndexSort::Newest, IndexSort::Changed, IndexSort::Label, IndexSort::Username, IndexSort::Retired];
pub const KINDS: [IndexKind; 9] = [IndexKind::Passwords, IndexKind::Files, IndexKind::Codes, IndexKind::Cards, IndexKind::Ids, IndexKind::Wifi, IndexKind::Notes, IndexKind::Secrets, IndexKind::All];

type Of<'a> = Option<(u8, &'a Arc<IndexPick>)>;
fn number_of(only: Of) -> u64 { only.map_or(0, |(at, _)| object(at)) }

fn view(at: u8, ix: &EntryIndex, a: IndexAsk, only: Of) -> IndexView {
    let frame = ask_frame(&a);
    let (sort, pill, asked, factored) = (a.sort, a.pill, a.kind, a.factor.is_some());
    let searched = !a.query.is_empty();
    let v = ix.view(a, only.map(|o| o.1.clone()));
    seen("view: long", v.long);
    seen("view: a site of several logins", !v.sites.is_empty());
    seen("view: recent", !v.recent.is_empty());
    seen("view: five recent", v.recent.len() == 20);
    seen("view: search finds", searched && !v.rows.is_empty());
    seen("view: search finds nothing", searched && v.rows.is_empty());
    seen("view: groups by label", matches!(sort, IndexSort::Label) && v.groups.len() > 2);
    seen("view: groups by username", matches!(sort, IndexSort::Username) && v.groups.len() > 2);
    seen("view: retired sort with a pick", matches!(sort, IndexSort::Retired) && only.is_some() && !v.rows.is_empty());
    seen("view: retired sort with a pill, no recent", matches!(sort, IndexSort::Retired) && pill.is_some() && !v.rows.is_empty());
    seen("view: kind changed to all", v.kind != asked);
    seen("view: by factor", factored && v.kind == IndexKind::Codes && !v.rows.is_empty());
    seen("view: with a pick", only.is_some() && !v.rows.is_empty());
    case("entry_index_view", &[&frame], &[object(at), number_of(only)], Some(view_frame(&v)));
    v
}

/// All an index says that takes no argument, or few.
fn says(at: u8, ix: &EntryIndex) {
    case("entry_index_count", &[], &[object(at)], Some(F::default().u32(ix.count()).0));
    let p = ix.passkeys();
    seen("passkeys: some", !p.is_empty());
    case("entry_index_passkeys", &[], &[object(at)], Some(p.iter().fold(F::default().u32(p.len() as u32), |f, p| f.u32(p.passkey).u32(p.login)).0));
}

fn factors(at: u8, ix: &EntryIndex, only: Of) -> Vec<IndexFactorChoice> {
    let all = ix.factors(only.map(|o| o.1.clone()));
    seen("factors: a number", all.iter().any(|c| matches!(c.factor, IndexFactor::Number { .. })));
    seen("factors: two emails", all.iter().filter(|c| matches!(c.factor, IndexFactor::Email { .. })).count() > 1);
    case("entry_index_factors", &[], &[object(at), number_of(only)], Some(all.iter().fold(F::default().u32(all.len() as u32), |f, c| factor(f, &c.factor).s(&c.shown).u32(c.count)).0));
    all
}

fn site(at: u8, ix: &EntryIndex, host: &str, used: &HashMap<String, u64>) {
    let got = ix.site(host.into(), used.clone());
    seen("site: some", !got.is_empty());
    seen("site: several", got.len() > 8);
    case("entry_index_site", &[host.as_bytes(), &used_frame(F::default(), used).0], &[object(at)], Some(F::default().b(&got).0));
}

fn files(at: u8, ix: &EntryIndex, r: &mut Rng, all: &[Entry]) {
    let some = |r: &mut Rng| match r.below(4) { 0 => folder(r, 2), 1 => all.iter().filter_map(|e| e.file.as_ref()).nth(r.below(9) as usize).map_or("Taxes".into(), |f| f.folder.clone()), _ => r.pick(&FOLDER).to_string() };
    let extra: Vec<String> = (0..r.below(4)).map(|_| some(r)).collect();
    let got = ix.folders(extra.clone());
    seen("folders: more than three", got.len() > 3);
    case("entry_index_folders", &[&F::default().texts(&extra).0], &[object(at)], Some(F::default().texts(&got).0));
    for _ in 0..3 {
        let f = some(r);
        let got = ix.files_in(f.clone());
        seen("files_in: some", !got.is_empty());
        case("entry_index_files_in", &[f.as_bytes()], &[object(at)], Some(F::default().b(&got).0));
        case("entry_index_count_in", &[f.as_bytes()], &[object(at)], Some(F::default().u32(ix.count_in(f.clone())).0));
        let q = if r.chance(6) { String::new() } else { query(r, all) };
        let got = ix.files_found(q.clone());
        seen("files_found: some", !got.is_empty() && !q.is_empty());
        case("entry_index_files_found", &[q.as_bytes()], &[object(at)], Some(F::default().b(&got).0));
        let from = some(r);
        let to = match r.below(3) { 0 => from.rfind('/').map_or(String::new(), |i| from[..i].into()), 1 => folder(r, 2), _ => some(r) };
        let got = ix.moved(from.clone(), to.clone());
        seen("moved: some", !got.is_empty());
        case("entry_index_moved", &[from.as_bytes(), to.as_bytes()], &[object(at)], Some(got.iter().fold(F::default().u32(got.len() as u32), |f, m| f.u32(m.row).s(&m.folder)).0));
    }
}

fn used(r: &mut Rng, all: &[Entry]) -> HashMap<String, u64> {
    if r.chance(3) { return HashMap::new(); }
    (0..r.below(12)).map(|_| (if all.is_empty() || r.chance(8) { "no".into() } else { r.pick_of(all).id.clone() }, time(r))).collect()
}

fn pick(at: u8, ix: &EntryIndex, r: &mut Rng, all: &[Entry], to: u8) -> Arc<IndexPick> {
    let ids: Vec<String> = (0..r.below(2 + all.len() as u64)).map(|_| if all.is_empty() || r.chance(9) { "no".into() } else { r.pick_of(all).id.clone() }).collect();
    let got = ix.pick(ids.clone());
    case("entry_index_pick", &[&F::default().texts(&ids).0], &[object(at)], makes(to));
    got
}

/// Questions of one index, `n` rounds; the picks are in place 60 and 61.
fn questions(r: &mut Rng, at: u8, ix: &EntryIndex, all: &[Entry], n: u64) {
    says(at, ix);
    let mine = pick(at, ix, r, all, 60);
    for _ in 0..n {
        let only: Of = r.chance(4).then_some((60, &mine));
        let ways = factors(at, ix, only);
        let ask = |r: &mut Rng, query: String| IndexAsk {
            query, sort: *r.pick_of(&SORTS), kind: if r.chance(3) { *r.pick_of(&KINDS) } else if r.chance(2) { IndexKind::All } else { IndexKind::Codes },
            factor: match r.below(6) { 0 => Some(IndexFactor::Number { digits: "1234".into() }), 1 => Some(IndexFactor::None), 2 | 3 if !ways.is_empty() => Some(r.pick_of(&ways).factor.clone()), _ => None },
            pill: *r.pick_of(&[None, None, Some(IndexPill::All), Some(IndexPill::Shared), Some(IndexPill::Decoy)]), used: used(r, all),
        };
        let a = ask(r, String::new());
        view(at, ix, a, only);
        let a = IndexAsk { sort: IndexSort::Name, ..ask(r, String::new()) };
        view(at, ix, a, None);
        // Letter by letter, as it is typed, and back.
        let whole: Vec<char> = query(r, all).chars().take(12).collect();
        for k in 1..=whole.len() { if k < 3 || r.chance(2) { let a = ask(r, whole[..k].iter().collect()); view(at, ix, a, if r.chance(4) { only } else { None }); } }
        let (q, h) = (query(r, all), if all.is_empty() || r.chance(4) { host(r, 2) } else { r.pick_of(all).host.clone() });
        let a = ask(r, q);
        view(at, ix, a, only);
        let u = used(r, all);
        site(at, ix, &h, &u);
        files(at, ix, r, all);
    }
    ends(60);
}

fn made(all: &[Entry], w: &HashMap<String, String>, to: u8) -> Arc<EntryIndex> {
    let ix = EntryIndex::new(Wiped(all.to_vec()), w.clone());
    case("entry_index_new", &[&F::default().entries(all).0, &words_frame(w)], &[], makes(to));
    ix
}

fn report() {
    for (what, n) in SEEN.lock().unwrap().iter() { eprintln!("{n:>9}  {what}{}", if *n == 0 { "   NONE" } else { "" }); }
}

fn plain(query: &str) -> IndexAsk { IndexAsk { query: query.into(), sort: IndexSort::Name, kind: IndexKind::All, factor: None, pill: None, used: HashMap::new() } }

/// No index: a number that is none, of another kind, or ended (place 99), and frames that do not read.
fn refused(r: &mut Rng, at: u8, pick: u8) {
    let (none, a) = ([0u8; 4], ask_frame(&plain("a")));
    for bad in [object(99), 0, r.next(), object(pick)] {
        for of in ["count", "passkeys"] { closed(&format!("entry_index_{of}"), &[], &[bad]); }
        for of in ["files_in", "count_in", "files_found"] { closed(&format!("entry_index_{of}"), &[b"a"], &[bad]); }
        for of in ["folders", "pick"] { closed(&format!("entry_index_{of}"), &[&none], &[bad]); }
        closed("entry_index_site", &[b"a", &none], &[bad]);
        closed("entry_index_moved", &[b"a", b"b"], &[bad]);
        closed("entry_index_view", &[&a], &[bad, 0]);
        closed("entry_index_factors", &[], &[bad, 0]);
        // `entry_index` has a none of its own.
        case("entry_index", &[&none], &[bad], None);
    }
    for bad in [object(99), 1, r.next(), object(at)] { closed("entry_index_view", &[&a], &[object(at), bad]); closed("entry_index_factors", &[], &[object(at), bad]); }
    case("entry_index", &[&none], &[object(at)], None);
    let long = [255u8, 255, 255, 255];
    for bad in [&b""[..], &long, &[1, 0, 0, 0], &[0; 5]] {
        case("entry_index", &[bad], &[object(at)], None);
        case("entry_index_new", &[bad, &none], &[], None);
        case("entry_index_new", &[&none, bad], &[], None);
        for of in ["folders", "pick"] { case(&format!("entry_index_{of}"), &[bad], &[object(at)], None); }
        case("entry_index_site", &[b"a", bad], &[object(at)], None);
    }
    for of in ["files_in", "count_in", "files_found"] { case(&format!("entry_index_{of}"), &[&[255]], &[object(at)], None); }
    case("entry_index_site", &[&[255], &none], &[object(at)], None);
    case("entry_index_moved", &[&[255], b""], &[object(at)], None);
    case("entry_index_moved", &[b"", &[255]], &[object(at)], None);
    // Of an empty text the ask is: sort, kind, factor, pill, used.
    let of = |tail: &[u8]| [&none[..], tail].concat();
    for bad in [of(&[6, 8, 0, 0, 0, 0, 0, 0]), of(&[0, 9, 0, 0, 0, 0, 0, 0]), of(&[0, 8, 2, 0, 0, 0, 0, 0]), of(&[0, 8, 1, 5, 0, 0, 0, 0, 0]), of(&[0, 8, 0, 1, 3, 0, 0, 0, 0]), of(&[0, 8, 0, 0, 0, 0, 0, 0, 0]), of(&[0, 8, 0, 0, 1, 0, 0, 0]), vec![1, 0, 0, 0, 255, 0, 8, 0, 0, 0, 0, 0, 0]] {
        case("entry_index_view", &[&bad], &[object(at), 0], None);
    }
}

pub fn cases(r: &mut Rng, scale: u64) {
    let all = vault_of(r, 5, 0, 9);
    let ix = made(&all, &HashMap::new(), 50);
    let _ = pick(50, &ix, r, &all, 61);
    made(&all, &HashMap::new(), 99);
    ends(99);
    refused(r, 50, 61);
    ends(50); ends(61);
    for round in 0..260 * scale {
        let n = match round % 26 { 0 => 0, 1 => 1, 2 => 400, 3..=6 => 100, k => 3 * k };
        let nasty = [0, 0, 1, 3, 8][(round % 5) as usize];
        // Few ids: several entries with one.
        let ids = if r.chance(5) { n / 2 + 1 } else { 1 << 40 };
        let all = if n == 0 { vec![] } else { vault_of(r, n, nasty, ids) };
        let w = app_words(r);
        let ix = made(&all, &w, 50);
        questions(r, 50, &ix, &all, 4);
        // A pick of another index, longer or shorter.
        let other = vault_of(r, 30, 0, 40);
        let ox = made(&other, &HashMap::new(), 51);
        let p = pick(51, &ox, r, &other, 61);
        let q = query(r, &all);
        view(50, &ix, IndexAsk { pill: Some(IndexPill::All), ..plain(&q) }, Some((61, &p)));
        factors(50, &ix, Some((61, &p)));
        for at in [50, 51, 61] { ends(at); }
    }
    report();
}

/// What a session keeps. Its log is the Rust's alone: Blood gets the entries `reconcile` gave,
/// by the export of list_hold.blood.
pub fn hold(r: &mut Rng, scale: u64) {
    use crate::sessions::{finalize, set};
    let fresh = || GIVEN.lock().unwrap().1.clear();
    let s = set(2, b"x", 0);
    let k = finalize(0, &s.sessions[0], &s.dealings, &s.parts[0], 10).unwrap();
    for round in 0..40 * scale {
        // Two vaults, and a session of the first: 30 and 31, 32 and 33.
        fresh();
        let a = create_vault_unlocked(&k).unwrap();
        case("create_vault_unlocked", &[], &[object(10)], Some(F::default().u8(0).u64(object(30)).u64(object(31)).0));
        let (vault, unlocked) = (a.vault, a.unlocked);
        let blob = vault.to_bytes().unwrap();
        let log = VaultLog::new();
        let (mut last, mut place, mut open) = (0u64, 0u8, vec![]);
        let mut own = None;
        // The list's number in the Rust, and the place of Blood's.
        let mut lists: Vec<(u64, u8)> = vec![];
        for step in 0..3 + r.below(6) {
            // One saved again, with the same texts: only its time is other, or its password too, or it is retired.
            let again = own.as_ref().filter(|(_, all): &&(Arc<EntryIndex>, Vec<Entry>)| !all.is_empty() && step > 0 && r.chance(4)).map(|(_, all)| r.pick_of(all).clone());
            if let Some(mut e) = again {
                e.updated_at = 1000 + step;
                match r.below(3) { 0 => e.password += "x", 1 => e.retired_at = 1000, _ => {} }
                seen("hold: one saved again", true);
                if let Ok(b) = unlocked.seal_entry(&vault, e) { let _ = log.add(b); }
            } else if !(step > 0 && r.chance(3)) {
                let n = 1 + r.below(8);
                for mut e in vault_of(r, n, if round % 2 == 0 { 0 } else { 3 }, 1 << 40) {
                    if r.chance(6) { e.id = "e1".into(); }
                    if e.id.is_empty() { continue; }
                    e.edit_of = None;
                    e.updated_at = 1000 + step;
                    if let Ok(b) = unlocked.seal_entry(&vault, e) { let _ = log.add(b); }
                }
            }
            let Ok(got) = unlocked.reconcile(&vault, &log, 5000) else { seen("hold: reconcile refused", true); continue };
            fresh();
            let same = got.list == last;
            seen("hold: the list before", same);
            seen("hold: a new list", !same);
            let frame = F::default().entries(&got.entries).0;
            if !same { place = 100 + step as u8; last = got.list; lists.push((got.list, place)); }
            let sum = [&blob, &frame].iter().flat_map(|b| b.iter().zip(1u64..)).fold(0u64, |s, (b, k)| s.wrapping_add(*b as u64 * k));
            // Blood is asked with the number of the one before.
            let before = if same { object(place) } else { lists.iter().rev().nth(1).map_or(0, |l| object(l.1)) };
            case("test_list_hold", &[&blob, &frame], &[object(31), before, sum], if same { Some(vec![1]) } else { makes(place) });
            if r.chance(2) {
                // Any list there was: the last two are there, an older one only while an index of it is.
                let (n, p) = *r.pick_of(&lists);
                let old = lists.iter().rev().take(2).all(|l| l.0 != n);
                let w = app_words(r);
                let to = 120 + open.len() as u8;
                let ix = entry_index(n, w.clone());
                seen("entry_index: none, changed twice", old && ix.is_none());
                seen("entry_index: changed twice, but an index has it", old && ix.is_some());
                case("entry_index", &[&words_frame(&w)], &[object(p)], if ix.is_some() { makes(to) } else { None });
                if let Some(ix) = ix { questions(r, to, &ix, &got.entries, 1); open.push(Some((to, ix))); }
            }
            if r.chance(4) && !open.is_empty() {
                let i = r.below(open.len() as u64) as usize;
                if let Some((at, ix)) = open[i].take() { drop(ix); ends(at); }
            }
            own = Some((made(&got.entries, &HashMap::new(), 98), got.entries));
        }
        // Locked: an index that an app has not let go of holds nothing more; the app's own does.
        drop(unlocked);
        ends(31);
        for (n, p) in &lists { assert!(entry_index(*n, HashMap::new()).is_none()); case("entry_index", &[&[0; 4]], &[object(*p)], None); }
        for (at, ix) in open.iter().flatten() {
            assert_eq!(ix.count(), 0);
            seen("an index of a session that ended", true);
            let all = vault_of(r, 3, 0, 9);
            questions(r, *at, ix, &all, 1);
        }
        if let Some((ix, all)) = &own { questions(r, 98, ix, all, 1); ends(98); }
        for (at, _) in open.iter().flatten() { ends(*at); }
        ends(30);
    }
    report();
}

/// `n` logins as an importer gives them: some 1 in 30 a file or note, 1 in 8 with a code.
pub fn large(n: u64) -> Vec<Entry> {
    let r = &mut Rng(5);
    (0..n).map(|i| {
        let mut e = Entry {
            id: format!("{:032x}", mix(i) as u128 * 0x1_0000_0001),
            host: format!("{}{}{}.{}", r.pick(&["", "", "www.", "login."]), r.pick(&["bank", "mail", "shop", "github", "travel", "news", "cloud", "games"]), r.below(n * 2 / 3 + 1), r.pick(&["com", "com", "de", "co.uk", "org"])),
            username: format!("{}{}@{}", r.pick(&["anna", "ben", "carla", "dmitri", "é.martin"]), r.below(20), r.pick(&["example.com", "mail.example", "bücher.example"])),
            password: format!("made up {i}"), notes: "a line of notes".into(), created_at: 1_600_000_000 + r.below(100_000_000), updated_at: 1_700_000_000 + r.below(9_000_000),
            label: r.pick(&["", "", "", "work", "finance", "Kids"]).into(), totp: r.chance(8).then(|| crate::slice::totp(r)), ..Entry::default()
        };
        match r.below(30) {
            0 => { e.item = Some(Item { kind: "note".into(), title: format!("Note {i}"), fields: HashMap::new(), folder: "Taxes".into() }); e.notes = "some words of a note that is longer than most. ".repeat(6); }
            1 => e.file = Some(FileRef { label: format!("Scan {i}"), name: format!("scan{i}.pdf"), mime: "a/b".into(), size: 9, blob: "00".into(), key: "11".into(), folder: "Scans".into() }),
            _ => {}
        }
        e
    }).collect()
}
