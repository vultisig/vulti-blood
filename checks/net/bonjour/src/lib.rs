//! The Blood calls, a random source, and random DNS messages.
use simple_dns::rdata::{RData, A, AAAA, NSEC, PTR, SRV, TXT};
use simple_dns::{Label, Name, Packet, PacketFlag, Question, ResourceRecord, CLASS, QCLASS, QTYPE, TYPE};

extern "C" {
    fn vn_dns_dump(d: *const u8, n: usize, out: *mut u8, cap: usize) -> i64;
    fn vn_dns_recode(d: *const u8, n: usize, out: *mut u8, cap: usize) -> i64;
    fn vn_dns_read(d: *const u8, n: usize) -> i64;
    fn blood_last_trap_code() -> i32;
}

fn call(f: unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i64, d: &[u8]) -> Option<Vec<u8>> {
    let mut out = vec![0u8; 1 << 20];
    let n = unsafe { f(d.as_ptr(), d.len(), out.as_mut_ptr(), out.len()) };
    let trap = unsafe { blood_last_trap_code() };
    assert_eq!(trap, 0, "Blood trapped on {d:02x?}");
    if n == -1 {
        return None;
    }
    assert!(n >= 0, "no room: {n}");
    out.truncate(n as usize);
    Some(out)
}
pub fn dump(d: &[u8]) -> Option<Vec<u8>> {
    call(vn_dns_dump, d)
}
pub fn recode(d: &[u8]) -> Option<Vec<u8>> {
    call(vn_dns_recode, d)
}
pub fn read(d: &[u8]) -> i64 {
    unsafe { vn_dns_read(d.as_ptr(), d.len()) }
}

/// splitmix64.
pub struct Rng(pub u64);
impl Rng {
    pub fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }
    pub fn below(&mut self, n: usize) -> usize {
        (self.next() % n as u64) as usize
    }
}

fn name(r: &mut Rng) -> Name<'static> {
    const L: [&str; 12] = ["_vulti", "_tcp", "local", "LOCAL", "a", "0123456789abcdef", "dev@mbp", "My. Phone", "Téléphone", "_services", "_dns-sd", "b"];
    let n = [0, 1, 2, 3, 3, 4, 4, 5][r.below(8)];
    let mut labels: Vec<Label<'static>> = Vec::new();
    for _ in 0..n {
        if r.below(12) == 0 {
            let len = 1 + r.below(63);
            labels.push(Label::new_unchecked((0..len).map(|_| r.next() as u8).collect::<Vec<u8>>()));
        } else {
            labels.push(Label::new_unchecked(L[r.below(L.len())].as_bytes()));
        }
    }
    if n > 1 && r.below(3) > 0 {
        labels.truncate(1);
        for l in ["_vulti", "_tcp", "local"] {
            labels.push(Label::new_unchecked(l.as_bytes()));
        }
    }
    let name = Name::new_with_labels(&labels);
    if labels.iter().map(|l| l.as_ref().len() + 1).sum::<usize>() > 254 {
        return Name::new_with_labels(&labels[..1]);
    }
    name
}

fn record(r: &mut Rng) -> ResourceRecord<'static> {
    let data = match r.below(8) {
        0 => RData::A(A { address: r.next() as u32 }),
        1 => RData::AAAA(AAAA { address: (r.next() as u128) << 64 | r.next() as u128 }),
        2 | 3 => RData::PTR(PTR(name(r))),
        4 => RData::SRV(SRV { priority: r.next() as u16, weight: r.next() as u16, port: r.next() as u16, target: name(r) }),
        5 => {
            let mut t = TXT::new();
            for _ in 0..r.below(4) {
                t.add_attribute(["auto", "a", "AUTO"][r.below(3)], [None, Some(&b"1"[..]), Some(&b""[..])][r.below(3)]).unwrap();
            }
            RData::TXT(t)
        }
        6 => {
            let mut all = vec![TYPE::A, TYPE::AAAA, TYPE::SRV, TYPE::TXT, TYPE::PTR, TYPE::NSEC];
            all.truncate(1 + r.below(6));
            RData::NSEC(NSEC::from_types(name(r), &all))
        }
        _ => {
            let n = 1 + r.below(40);
            let bytes: Vec<u8> = (0..n).map(|_| r.next() as u8).collect();
            RData::NULL(65280 + r.below(9) as u16, simple_dns::rdata::NULL::new(Box::leak(bytes.into_boxed_slice())).unwrap())
        }
    };
    let class = [CLASS::IN, CLASS::IN, CLASS::IN, CLASS::CH][r.below(4)];
    ResourceRecord::new(name(r), class, [0, 10, 120, 4500, r.next() as u32][r.below(5)], data).with_cache_flush(r.below(2) == 0)
}

/// A message the reference makes.
pub fn message(r: &mut Rng) -> Packet<'static> {
    let mut p = if r.below(2) == 0 { Packet::new_query(0) } else { Packet::new_reply(0) };
    if r.below(4) == 0 {
        p.set_id(r.next() as u16);
    }
    if r.below(3) == 0 {
        p.set_flags(PacketFlag::AUTHORITATIVE_ANSWER);
    }
    if r.below(8) == 0 {
        p.set_flags(PacketFlag::TRUNCATION);
    }
    for _ in 0..r.below(4) {
        let t = [QTYPE::ANY, TYPE::PTR.into(), TYPE::SRV.into(), TYPE::A.into(), TYPE::TXT.into()][r.below(5)];
        let c = [QCLASS::ANY, CLASS::IN.into()][r.below(2)];
        p.questions.push(Question::new(name(r), t, c, r.below(2) == 0));
    }
    let much = if r.below(40) == 0 { 300 } else { 5 };
    for _ in 0..r.below(much) {
        p.answers.push(record(r));
    }
    for _ in 0..r.below(3) {
        p.name_servers.push(record(r));
    }
    for _ in 0..r.below(4) {
        p.additional_records.push(record(r));
    }
    p
}

struct Cur<'a>(&'a [u8]);
impl<'a> Cur<'a> {
    fn take(&mut self, n: usize) -> &'a [u8] {
        let (a, b) = self.0.split_at(n);
        self.0 = b;
        a
    }
    fn u8(&mut self) -> u8 {
        self.take(1)[0]
    }
    fn u16(&mut self) -> u16 {
        u16::from_be_bytes(self.take(2).try_into().unwrap())
    }
    fn u32(&mut self) -> u32 {
        u32::from_be_bytes(self.take(4).try_into().unwrap())
    }
    fn text(&mut self) -> &'a [u8] {
        let n = self.u32() as usize;
        self.take(n)
    }
}

fn wire(n: &Name) -> Vec<u8> {
    let mut v = Vec::new();
    for l in n.as_bytes() {
        v.push(l.len() as u8);
        v.extend_from_slice(l);
    }
    v.push(0);
    v
}

/// What the Blood read against what the reference read; the first difference.
/// `raw`: whether the Blood kept a record of a type it does not know.
pub fn same(d: &[u8], dump: &[u8], p: &Packet) -> Result<(), String> {
    let mut c = Cur(dump);
    macro_rules! eq {
        ($a:expr, $b:expr, $w:expr) => {{
            let (a, b) = ($a, $b);
            if a != b {
                return Err(format!("{}: Blood {:?}, reference {:?}", $w, a, b));
            }
        }};
    }
    eq!(c.u16(), p.id(), "id");
    eq!(c.u16(), u16::from_be_bytes([d[2], d[3]]), "flags");
    eq!(c.u16() as usize, p.questions.len(), "questions");
    for q in &p.questions {
        eq!(c.text(), &wire(&q.qname)[..], "question name");
        eq!(c.u16(), u16::from(q.qtype), "question type");
        eq!(c.u16(), u16::from(q.qclass), "question class");
        eq!(c.u8() == 1, q.unicast_response, "QU");
    }
    for (what, rs) in [("answer", &p.answers), ("authority", &p.name_servers), ("additional", &p.additional_records)] {
        // The reference takes one OPT out of the additional records.
        let mut opt = what == "additional" && p.opt().is_some();
        let n = c.u16() as usize;
        eq!(n, rs.len() + opt as usize, what);
        let mut it = rs.iter();
        for _ in 0..n {
            let (name, kind, class, flush, ttl, tag) = (c.text(), c.u16(), c.u16(), c.u8(), c.u32(), c.u8());
            let (mut ports, mut second) = ([0u16; 3], &[][..]);
            if tag == 4 {
                ports = [c.u16(), c.u16(), c.u16()];
            }
            let first = c.text();
            if tag == 6 {
                second = c.text();
            }
            if opt && kind == 41 {
                opt = false;
                continue;
            }
            let r = it.next().ok_or("one record too many")?;
            eq!(name, &wire(&r.name)[..], "record name");
            eq!(kind, u16::from(r.rdata.type_code()), "record type");
            if kind == 41 {
                continue;
            }
            eq!(class, r.class as u16, "record class");
            eq!(flush == 1, r.cache_flush, "flush");
            eq!(ttl, r.ttl, "ttl");
            let want: (u8, [u16; 3], Vec<u8>, Vec<u8>) = match &r.rdata {
                RData::A(a) => (1, [0; 3], a.address.to_be_bytes().to_vec(), vec![]),
                RData::AAAA(a) => (2, [0; 3], a.address.to_be_bytes().to_vec(), vec![]),
                RData::PTR(n) => (3, [0; 3], wire(n), vec![]),
                RData::SRV(s) => (4, [s.priority, s.weight, s.port], wire(&s.target), vec![]),
                RData::TXT(t) => {
                    let mut v = vec![];
                    for (k, val) in t.iter_raw() {
                        v.push((k.len() + val.map_or(0, |x| x.len() + 1)) as u8);
                        v.extend_from_slice(k);
                        if let Some(x) = val {
                            v.push(b'=');
                            v.extend_from_slice(x);
                        }
                    }
                    // iter_raw leaves out strings without a key: compared by
                    // their bytes alone then.
                    if v != first {
                        v = first.to_vec();
                        let mut whole = simple_dns::rdata::TXT::new();
                        let mut at = 0;
                        while at < first.len() {
                            let n = first[at] as usize;
                            whole.add_char_string(simple_dns::CharacterString::new(&first[at + 1..at + 1 + n]).unwrap());
                            at += 1 + n;
                        }
                        if &whole != t {
                            return Err("TXT".into());
                        }
                    }
                    (5, [0; 3], v, vec![])
                }
                RData::NSEC(n) => {
                    let mut v = vec![];
                    for w in &n.type_bit_maps {
                        v.push(w.window_block);
                        v.push(w.bitmap.len() as u8);
                        v.extend_from_slice(&w.bitmap);
                    }
                    (6, [0; 3], wire(&n.next_name), v)
                }
                RData::NULL(_, b) => (0, [0; 3], b.get_data().to_vec(), vec![]),
                RData::Empty(_) => (0, [0; 3], vec![], vec![]),
                // A type only the reference knows: the Blood kept its bytes.
                _ if tag == 0 => continue,
                _ => return Err(format!("type {kind} read as {tag}")),
            };
            eq!((tag, ports, first, second), (want.0, want.1, &want.2[..], &want.3[..]), format!("data of type {kind}"));
        }
        if it.next().is_some() {
            return Err("one record too few".into());
        }
    }
    if !c.0.is_empty() {
        return Err("bytes left".into());
    }
    Ok(())
}

pub fn recode_into(d: &[u8], out: &mut [u8]) -> usize {
    unsafe { vn_dns_recode(d.as_ptr(), d.len(), out.as_mut_ptr(), out.len()) as usize }
}

/// The types of the records the Blood kept as bytes that were not empty.
pub fn raw_types(dump: &[u8]) -> Vec<u16> {
    let mut c = Cur(dump);
    let mut out = vec![];
    c.u32();
    for _ in 0..c.u16() {
        c.text();
        c.take(5);
    }
    for _ in 0..3 {
        for _ in 0..c.u16() {
            c.text();
            let kind = c.u16();
            c.take(7);
            let tag = c.u8();
            if tag == 4 {
                c.take(6);
            }
            let first = c.text();
            if tag == 6 {
                c.text();
            }
            if tag == 0 && !first.is_empty() {
                out.push(kind);
            }
        }
    }
    out
}

/// A message at the edge of what is allowed, made by hand: names around 255
/// bytes, type windows out of order or too long, records whose length lies.
pub fn edge(r: &mut Rng) -> Vec<u8> {
    let mut d = vec![0, 0, 0x84, 0, 0, 0, 0, 2, 0, 0, 0, 0];
    for _ in 0..2 {
        let (kind, mut data): (u16, Vec<u8>);
        let mut len: Option<usize> = None;
        d.extend_from_slice(b"\x01a\x00");
        match r.below(4) {
            0 => {
                // Three labels of 63 and one that makes it 253 to 257 in all.
                kind = 12;
                data = vec![];
                for n in [63, 63, 63, 253 + r.below(5) - 194] {
                    data.push(n as u8);
                    data.extend(std::iter::repeat(b'n').take(n));
                }
                data.push(0);
            }
            1 => {
                kind = 47;
                data = b"\x01a\x00".to_vec();
                for _ in 0..r.below(4) {
                    data.push(r.below(3) as u8);
                    let n = [0, 1, 6, 31, 32, 33][r.below(6)];
                    data.push(n as u8);
                    data.extend((0..n).map(|_| r.next() as u8));
                }
            }
            2 => {
                kind = [1, 28, 33, 16, 12][r.below(5)];
                data = vec![2; r.below(20)];
                len = Some(r.below(20));
            }
            _ => {
                // As before, but the length is true: cut short, or with more after it.
                kind = [1, 28, 33, 16, 12][r.below(5)];
                data = vec![0; r.below(20)];
            }
        }
        d.extend_from_slice(&kind.to_be_bytes());
        d.extend_from_slice(&[0x80, 1, 0, 0, 0, 120]);
        d.extend_from_slice(&(len.unwrap_or(data.len()) as u16).to_be_bytes());
        d.extend_from_slice(&data);
    }
    d
}

/// A message so long that pointers cannot reach its last names.
pub fn long(r: &mut Rng) -> Packet<'static> {
    let mut p = Packet::new_reply(0);
    let few: Vec<Name<'static>> = (0..6).map(|_| name(r)).collect();
    for i in 0..110 {
        let bytes: Vec<u8> = vec![i as u8; 200 + r.below(9)];
        let data = RData::NULL(65280, simple_dns::rdata::NULL::new(Box::leak(bytes.into_boxed_slice())).unwrap());
        let n = if i < 70 { Name::new_with_labels(&[]) } else { few[r.below(6)].clone() };
        p.answers.push(ResourceRecord::new(n, CLASS::IN, 1, data));
    }
    p
}
