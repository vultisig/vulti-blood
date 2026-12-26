//! Entries: whole ones as frames, and vulti-ffi's functions about one.

use crate::common::*;
use crate::slice::{password, totp, when, DAY, HOSTS, NOW, PIECES};
use vulti_ffi::*;

/// Texts that trimming, casing and JSON treat in their own ways.
pub const TEXTS: [&str; 22] = [
    "", " ", "work", "Work", "WORK ", " Finance", "two  words", "tab\tand\nline", "\u{a0}wide\u{3000}", "ÉCOLE", "İstanbul", "straße", "Ωmega ΣΑΣ", "密码", "🔑 key",
    "\"quoted\\\"", "\u{0}\u{1f}\u{7f}\u{85}", "ﬁne", "a very long label that is past it", "exactly twenty-four char", "no label", "Other",
];

pub fn some_text(r: &mut Rng) -> String {
    match r.below(4) { 0 => format!("{}{}", r.pick(&TEXTS), r.pick(&PIECES)), 1 => r.pick(&PIECES).into(), _ => r.pick(&TEXTS).into() }
}

pub fn item(r: &mut Rng) -> Item {
    let keys = ["number", "cvv", "expiry", "holder", "network", "ssid", "password", "security", "hidden", "first", "last", "full_name", "type", "secret", "photos", "public_key", "new"];
    Item {
        kind: r.pick(&["card", "identity", "wifi", "note", "ssh", "secret", "", "new"]).into(),
        title: some_text(r),
        fields: (0..r.below(7)).map(|_| (r.pick(&keys).to_string(), some_text(r))).collect(),
        folder: r.pick(&["", "Taxes", " Taxes / /2025/", "../..", "a/b/c"]).into(),
    }
}

pub fn entry(r: &mut Rng) -> Entry {
    Entry {
        id: format!("e{}", r.below(1000)),
        host: r.pick(&HOSTS).into(),
        username: some_text(r),
        password: password(r),
        notes: some_text(r),
        quick: r.chance(2),
        created_at: when(r),
        updated_at: when(r),
        deleted: r.chance(12),
        file: r.chance(8).then(|| FileRef { label: some_text(r), name: some_text(r), mime: "a/b".into(), size: r.next(), blob: "00".into(), key: "11".into(), folder: "x/y".into() }),
        totp: r.chance(3).then(|| totp(r)),
        passkey: r.chance(8).then(|| Passkey {
            rp_id: r.pick(&HOSTS).into(), credential_id: vec![1, 2, 3], user_handle: vec![], user_name: some_text(r), user_display_name: some_text(r),
            private_key: (0..32).map(|_| r.next() as u8).collect(), created_at: when(r),
        }),
        edit_of: r.chance(9).then(|| some_text(r)),
        password_history: (0..r.below(12)).map(|_| PastPassword { password: password(r), replaced_at: when(r) }).collect(),
        item: r.chance(5).then(|| item(r)),
        login_url: r.chance(4).then(|| "https://bank.com/in".into()),
        owner_code: r.chance(9),
        retired_at: if r.chance(9) { when(r) } else { 0 },
        second_factor: r.chance(6).then(|| SecondFactor { method: some_text(r), detail: some_text(r) }),
        keeps_password: r.chance(9),
        changes: (0..r.below(3)).map(|_| some_text(r)).collect(),
        note_line: if r.chance(9) { some_text(r) } else { String::new() },
        label: some_text(r),
        alt_hosts: (0..r.below(3)).map(|_| r.pick(&HOSTS).into()).collect(),
        agent_change: r.chance(9),
    }
}

impl F {
    pub fn texts(mut self, all: &[String]) -> F {
        self = self.u32(all.len() as u32);
        for s in all { self = self.s(s); }
        self
    }
    pub fn some<T>(self, v: &Option<T>, put: impl Fn(F, &T) -> F) -> F {
        match v { Some(v) => put(self.u8(1), v), None => self.u8(0) }
    }
    /// The fields by name, as Blood gives them: a dictionary has no order.
    pub fn item(mut self, i: &Item) -> F {
        let mut fields: Vec<_> = i.fields.iter().collect();
        fields.sort();
        self = self.s(&i.kind).s(&i.title).u32(fields.len() as u32);
        for (k, v) in fields { self = self.s(k).s(v); }
        self.s(&i.folder)
    }
    pub fn file(self, f: &FileRef) -> F { self.s(&f.label).s(&f.name).s(&f.mime).u64(f.size).s(&f.blob).s(&f.key).s(&f.folder) }
    pub fn passkey(self, p: &Passkey) -> F {
        self.s(&p.rp_id).b(&p.credential_id).b(&p.user_handle).s(&p.user_name).s(&p.user_display_name).b(&p.private_key).u64(p.created_at)
    }
    pub fn past(mut self, all: &[PastPassword]) -> F {
        self = self.u32(all.len() as u32);
        for p in all { self = self.s(&p.password).u64(p.replaced_at); }
        self
    }
    pub fn entry(self, e: &Entry) -> F {
        self.s(&e.id).s(&e.host).s(&e.username).s(&e.password).s(&e.notes).bit(e.quick).u64(e.created_at).u64(e.updated_at).bit(e.deleted)
            .some(&e.file, F::file).some(&e.totp, F::totp).some(&e.passkey, F::passkey).some(&e.edit_of, |f, s| f.s(s)).past(&e.password_history)
            .some(&e.item, F::item).some(&e.login_url, |f, s| f.s(s)).bit(e.owner_code).u64(e.retired_at)
            .some(&e.second_factor, |f, s| f.s(&s.method).s(&s.detail)).bit(e.keeps_password).texts(&e.changes).s(&e.note_line).s(&e.label)
            .texts(&e.alt_hosts).bit(e.agent_change)
    }
    pub fn entries(mut self, all: &[Entry]) -> F {
        self = self.u32(all.len() as u32);
        for e in all { self = self.entry(e); }
        self
    }
}

fn text(s: &str) -> Answer { Some(F::default().s(s).0) }

/// Use records, some of them damaged, for ids `e0` to `e19`.
fn usage(r: &mut Rng) -> Vec<UsageRecord> {
    let today = NOW / DAY;
    (0..r.below(5)).map(|_| UsageRecord {
        device: r.below(4) as u8,
        notes: match r.below(9) {
            0 => r.pick(&["", "{}", r#"{"v":2,"since":1,"u":{}}"#, r#"{"v":1,"u":{"e1":5}}"#, r#"{"v":1,"since":"x","u":{"e1":["y",1,2],"e2":[]}}"#]).into(),
            _ => {
                let uses: Vec<String> = (0..r.below(20)).map(|i| {
                    let days: String = (0..r.below(6)).map(|_| format!(",{},{}", match r.below(12) { 0 => 4_294_967_295, 1 => today + 1, _ => today - r.below(800) }, r.below(9))).collect();
                    let last = if r.chance(9) { when(r) } else { NOW - r.below(900 * DAY) };
                    format!("\"e{}\":[{last}{days}]", if r.chance(9) { 1 } else { i })
                }).collect();
                format!(r#"{{"v":1,"since":{},"u":{{{}}}}}"#, today - r.below(900), uses.join(","))
            }
        },
    }).collect()
}

fn usage_frame(all: &[UsageRecord]) -> Vec<u8> {
    all.iter().fold(F::default().u32(all.len() as u32), |f, u| f.u8(u.device).s(&u.notes)).0
}

fn recent(r: &mut Rng, most: u64) -> Vec<RecentUse> {
    (0..r.below(most)).map(|_| RecentUse { id: if r.chance(20) { some_text(r) } else { format!("e{}", r.below(most)) }, used_at: if r.chance(9) { when(r) } else { NOW - r.below(9000) } }).collect()
}

fn recent_frame(all: &[RecentUse]) -> Vec<u8> {
    all.iter().fold(F::default().u32(all.len() as u32), |f, u| f.s(&u.id).u64(u.used_at)).0
}

pub fn cases(r: &mut Rng, scale: u64) {
    case("login_labels", &[], &[], Some(F::default().texts(&login_labels()).0));
    case("second_factor_methods", &[], &[], Some(F::default().texts(&second_factor_methods()).0));
    for s in login_labels().iter().map(String::as_str).chain(second_factor_methods().iter().map(String::as_str)).chain(TEXTS) {
        case("login_label_name", &[s.as_bytes()], &[], text(&login_label_name(s.into())));
        case("second_factor_label", &[s.as_bytes()], &[], text(&second_factor_label(s.into())));
        case("clean_label", &[s.as_bytes()], &[], clean_label(s.into()).map(|l| F::default().s(&l).0));
    }
    for _ in 0..10_000 * scale {
        let s = some_text(r);
        case("login_label_name", &[s.as_bytes()], &[], text(&login_label_name(s.clone())));
        case("second_factor_label", &[s.as_bytes()], &[], text(&second_factor_label(s.clone())));
        case("clean_label", &[s.as_bytes()], &[], clean_label(s.clone()).map(|l| F::default().s(&l).0));
        let used: Vec<String> = (0..r.below(9)).map(|_| some_text(r)).collect();
        case("label_menu", &[&F::default().texts(&used).0], &[], Some(F::default().texts(&label_menu(used)).0));
        let host = r.pick(&HOSTS).to_string();
        let alt: Vec<String> = (0..r.below(16)).map(|i| match r.below(4) { 0 => r.pick(&HOSTS).into(), 1 => some_text(r), 2 => format!("a{i}.okta.com"), _ => format!("x.site{i}.co.uk") }).collect();
        case("clean_alt_hosts", &[host.as_bytes(), &F::default().texts(&alt).0], &[], Some(F::default().texts(&clean_alt_hosts(host.clone(), alt)).0));
        let (notes, line) = (format!("{}{}{}", some_text(r), r.pick(&["", "\n", "\r\n", "\n\n"]), some_text(r)), some_text(r));
        let line = if r.chance(3) { notes.lines().last().unwrap_or("").into() } else { line };
        case("with_note_line", &[notes.as_bytes(), line.as_bytes()], &[], text(&with_note_line(notes.clone(), line.clone())));

        let (was, mut now_is) = (entry(r), entry(r));
        if r.chance(3) { now_is.password = was.password.clone(); }
        if r.chance(3) { if let Some(p) = was.password_history.last() { now_is.password = p.password.clone(); } }
        let at = when(r);
        let (a, b) = (F::default().entry(&was).0, F::default().entry(&now_is).0);
        case("with_password_history", &[&a, &b], &[at], Some(F::default().entry(&with_password_history(was.clone(), now_is, at)).0));

        let save = PendingSave {
            password: match r.below(4) { 0 => was.password.clone(), 1 => was.password_history.first().map_or(String::new(), |p| p.password.clone()), 2 => was.password_history.last().map_or(String::new(), |p| p.password.clone()), _ => password(r) },
            keeps_password: r.chance(6), saved_at: match was.password_history.first() { Some(p) if r.chance(2) => p.replaced_at.wrapping_add(r.below(3)).wrapping_sub(1), _ => when(r) },
            record: String::new(), host: String::new(), username: String::new(), notes: String::new(), edit_of: None, second_factor: None, matches: vec![], retire: false,
            changes: vec![], note_line: String::new(), item: None, agent_change: false,
        };
        let args = (save.password.clone(), save.keeps_password as u64, save.saved_at);
        let said = match pending_password(save, was.clone()) {
            PendingPassword::Same => F::default().u8(0),
            PendingPassword::Earlier { until } => F::default().u8(1).u64(until),
            PendingPassword::Older { changed } => F::default().u8(2).u64(changed),
            PendingPassword::New => F::default().u8(3),
        };
        case("pending_password", &[args.0.as_bytes(), was.password.as_bytes(), &F::default().past(&was.password_history).0], &[args.1, args.2], Some(said.0));

        let (all, own) = (usage(r), recent(r, 20));
        let (frame, device) = (usage_frame(&all), r.below(4) as u8);
        let at = if r.chance(9) { when(r) } else { NOW };
        case("uses_entry", &[&frame, &recent_frame(&own)], &[device as u64, at], uses_entry(device, all.clone(), own, at).map(|e| F::default().entry(&e).0));
        let id = format!("e{}", r.below(21));
        let u = entry_usage(all, id.clone(), at);
        let devices = |f: F| u.devices.iter().fold(f.u32(u.devices.len() as u32), |f, d| f.u8(d.device).u32(d.count));
        case("entry_usage", &[&frame, id.as_bytes()], &[at],
            Some(devices(u.months.iter().fold(F::default().u32(u.total).u32(u.recent).u64(u.last_used).u32(u.months.len() as u32), |f, m| f.u32(*m))).0));
        let seen: Vec<DeviceSeen> = (0..r.below(5)).map(|_| DeviceSeen { id: r.below(4) as u8, name: some_text(r), synced_at: 0, watermark: 0 }).collect();
        let names = seen.iter().fold(F::default().u32(seen.len() as u32), |f, d| f.u8(d.id).s(&d.name)).0;
        case("usage_line", &[&devices(F::default()).0, &names], &[u.total as u64], usage_line(u.clone(), seen).map(|s| F::default().s(&s).0));
        let most = if r.chance(50) { 1500 } else { 30 };
        let uses = recent(r, most);
        case("recent_entry", &[&recent_frame(&uses)], &[device as u64, at], Some(F::default().entry(&recent_entry(device, uses.clone(), at).ok().expect("an entry")).0));
    }
}
