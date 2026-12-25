//! JSON as the tools read and write it. An argument can hold a secret (a
//! note, a private key to keep), so every text is wiped when it is dropped:
//! `serde_json::Value` leaves its texts behind.

use super::Secret;
use zeroize::Zeroizing;

/// Deeper than any message is; a deeper one is refused, not followed.
const MAX_DEPTH: usize = 32;

/// (No `Debug`: it would print what it holds.)
#[derive(Clone)]
pub(super) enum Json {
    Null,
    Bool(bool),
    Whole(i64),
    Real(f64),
    Text(Secret),
    List(Vec<Json>),
    /// In the order written; a name given twice has its last value.
    Object(Vec<(Secret, Json)>),
    /// A value kept as it was written: a request's id.
    Raw(String),
}

impl Json {
    pub fn text(s: impl Into<String>) -> Json {
        Json::Text(Zeroizing::new(s.into()))
    }

    pub fn whole(n: usize) -> Json {
        Json::Whole(n as i64)
    }

    /// A member that is there and not null.
    pub fn get(&self, key: &str) -> Option<&Json> {
        let Json::Object(members) = self else {
            return None;
        };
        let (_, v) = members.iter().find(|(k, _)| **k == key)?;
        (!matches!(v, Json::Null)).then_some(v)
    }

    /// A member that is a text; anything else is as if it were not there.
    pub fn str(&self, key: &str) -> Option<&str> {
        match self.get(key) {
            Some(Json::Text(s)) => Some(s),
            _ => None,
        }
    }

    pub fn bool(&self, key: &str) -> Option<bool> {
        match self.get(key) {
            Some(Json::Bool(b)) => Some(*b),
            _ => None,
        }
    }

    /// A member that is a number, its fraction cut off.
    pub fn number(&self, key: &str) -> Option<i64> {
        match self.get(key) {
            Some(Json::Whole(n)) => Some(*n),
            Some(Json::Real(r)) => Some(*r as i64),
            _ => None,
        }
    }

    pub fn is_object(&self) -> bool {
        matches!(self, Json::Object(_))
    }

    pub fn put(&mut self, key: &str, value: Json) {
        if let Json::Object(members) = self {
            members.push((Zeroizing::new(key.to_owned()), value));
        }
    }

    /// The bytes [`write`](Json::write) writes, or more.
    fn room(&self) -> usize {
        let text = |s: &str| {
            2 + s
                .bytes()
                .map(|b| if b < 0x20 { 6 } else { 2 })
                .sum::<usize>()
        };
        match self {
            Json::Null | Json::Bool(_) => 5,
            Json::Whole(_) | Json::Real(_) => 32,
            Json::Text(s) => text(s),
            Json::Raw(s) => s.len(),
            Json::List(l) => 2 + l.iter().map(|v| v.room() + 1).sum::<usize>(),
            Json::Object(o) => 2 + o.iter().map(|(k, v)| text(k) + v.room() + 2).sum::<usize>(),
        }
    }

    /// The text of it, in one piece that never moved.
    pub fn written(&self) -> Secret {
        let mut out = Zeroizing::new(String::with_capacity(self.room()));
        self.write(&mut out);
        out
    }

    fn write(&self, out: &mut String) {
        match self {
            Json::Null => out.push_str("null"),
            Json::Bool(b) => out.push_str(if *b { "true" } else { "false" }),
            Json::Whole(n) => out.push_str(&n.to_string()),
            Json::Real(r) => out.push_str(&r.to_string()),
            Json::Text(s) => quote(s, out),
            Json::Raw(s) => out.push_str(s),
            Json::List(l) => {
                out.push('[');
                for (i, v) in l.iter().enumerate() {
                    if i > 0 {
                        out.push(',');
                    }
                    v.write(out);
                }
                out.push(']');
            }
            Json::Object(o) => {
                out.push('{');
                for (i, (k, v)) in o.iter().enumerate() {
                    if i > 0 {
                        out.push(',');
                    }
                    quote(k, out);
                    out.push(':');
                    v.write(out);
                }
                out.push('}');
            }
        }
    }

    /// One object; the value of its own member `raw` is checked and kept as it
    /// was written. `None`: not JSON (RFC 8259), not an object, or too deep.
    pub fn parse(text: &str, raw: &str) -> Option<Json> {
        let mut p = Parser {
            text,
            at: 0,
            depth: 0,
            raw,
        };
        p.space();
        let v = p.value()?;
        p.space();
        (p.at == text.len() && v.is_object()).then_some(v)
    }
}

/// `{"a": 1, …}` with the members in this order.
macro_rules! object {
    ($($key:literal : $value:expr),* $(,)?) => {{
        #[allow(unused_mut)]
        let mut o = $crate::agent_tools::json::Json::Object(Vec::new());
        $(o.put($key, $value);)*
        o
    }};
}
pub(super) use object;

fn quote(s: &str, out: &mut String) {
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '\u{8}' => out.push_str("\\b"),
            '\u{C}' => out.push_str("\\f"),
            c if c < ' ' => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
}

/// A name given twice keeps its first place and has its last value. (By
/// sorting: a message of a hundred thousand names must not hold up the other
/// agents, and looking each up among those before it did.)
fn each_once(mut members: Vec<(Secret, Json)>) -> Vec<(Secret, Json)> {
    let mut order: Vec<usize> = (0..members.len()).collect();
    order.sort_by(|&a, &b| members[a].0.as_str().cmp(members[b].0.as_str()));
    let mut again = vec![false; members.len()];
    // Equal names are side by side now, in the order written.
    let mut first = 0;
    for (i, &at) in order.iter().enumerate() {
        if i > 0 && members[at].0 == members[first].0 {
            members[first].1 = std::mem::replace(&mut members[at].1, Json::Null);
            again[at] = true;
        } else {
            first = at;
        }
    }
    if again.contains(&true) {
        let mut again = again.into_iter();
        members.retain(|_| !again.next().unwrap_or(false));
    }
    members
}

struct Parser<'a> {
    text: &'a str,
    at: usize,
    depth: usize,
    raw: &'a str,
}

impl Parser<'_> {
    fn peek(&self) -> Option<u8> {
        self.text.as_bytes().get(self.at).copied()
    }

    fn take(&mut self, b: u8) -> Option<()> {
        (self.peek()? == b).then(|| self.at += 1)
    }

    fn space(&mut self) {
        while matches!(self.peek(), Some(b' ' | b'\n' | b'\r' | b'\t')) {
            self.at += 1;
        }
    }

    fn word(&mut self, word: &str, v: Json) -> Option<Json> {
        self.text[self.at..].starts_with(word).then(|| {
            self.at += word.len();
            v
        })
    }

    fn value(&mut self) -> Option<Json> {
        match self.peek()? {
            b'{' => self.nested(Self::object),
            b'[' => self.nested(Self::list),
            b'"' => self.string().map(Json::Text),
            b't' => self.word("true", Json::Bool(true)),
            b'f' => self.word("false", Json::Bool(false)),
            b'n' => self.word("null", Json::Null),
            _ => {
                let n = self.number()?;
                match n.parse() {
                    Ok(whole) => Some(Json::Whole(whole)),
                    Err(_) => {
                        let real: f64 = n.parse().ok()?;
                        real.is_finite().then_some(Json::Real(real))
                    }
                }
            }
        }
    }

    fn nested(&mut self, read: fn(&mut Self) -> Option<Json>) -> Option<Json> {
        self.at += 1;
        self.depth += 1;
        if self.depth > MAX_DEPTH {
            return None;
        }
        let v = read(self)?;
        self.depth -= 1;
        Some(v)
    }

    /// Whether another member follows; `None` when neither it nor the end does.
    fn more(&mut self, end: u8) -> Option<bool> {
        self.space();
        if self.take(end).is_some() {
            return Some(false);
        }
        self.take(b',').map(|()| true)
    }

    fn object(&mut self) -> Option<Json> {
        let mut members: Vec<(Secret, Json)> = Vec::new();
        self.space();
        if self.take(b'}').is_some() {
            return Some(Json::Object(members));
        }
        loop {
            self.space();
            let key = self.string()?;
            self.space();
            self.take(b':')?;
            self.space();
            let v = if self.depth == 1 && *key == self.raw {
                self.kept()?
            } else {
                self.value()?
            };
            members.push((key, v));
            if !self.more(b'}')? {
                return Some(Json::Object(each_once(members)));
            }
        }
    }

    /// A value as it is written: a number however large is one.
    fn kept(&mut self) -> Option<Json> {
        let from = self.at;
        if matches!(self.peek()?, b'-' | b'0'..=b'9') {
            self.number()?;
        } else if let Json::Null = self.value()? {
            return Some(Json::Null);
        }
        Some(Json::Raw(self.text[from..self.at].to_owned()))
    }

    fn list(&mut self) -> Option<Json> {
        let mut list = Vec::new();
        self.space();
        if self.take(b']').is_some() {
            return Some(Json::List(list));
        }
        loop {
            self.space();
            list.push(self.value()?);
            if !self.more(b']')? {
                return Some(Json::List(list));
            }
        }
    }

    fn number(&mut self) -> Option<&str> {
        let from = self.at;
        let digits = |p: &mut Self| {
            let start = p.at;
            while matches!(p.peek(), Some(b'0'..=b'9')) {
                p.at += 1;
            }
            (p.at > start).then_some(())
        };
        let _ = self.take(b'-');
        if self.take(b'0').is_none() {
            digits(self)?;
        }
        if self.take(b'.').is_some() {
            digits(self)?;
        }
        if matches!(self.peek(), Some(b'e' | b'E')) {
            self.at += 1;
            if matches!(self.peek(), Some(b'+' | b'-')) {
                self.at += 1;
            }
            digits(self)?;
        }
        Some(&self.text[from..self.at])
    }

    fn string(&mut self) -> Option<Secret> {
        self.take(b'"')?;
        // As long as what is written at most: the text never moves.
        let rest = &self.text.as_bytes()[self.at..];
        let mut skip = false;
        let end = rest.iter().position(|&b| {
            let ends = b == b'"' && !skip;
            skip = b == b'\\' && !skip;
            ends
        })?;
        let mut out = Zeroizing::new(String::with_capacity(end));
        loop {
            let run = self.text.as_bytes()[self.at..]
                .iter()
                .position(|&b| b == b'"' || b == b'\\' || b < 0x20)?;
            out.push_str(&self.text[self.at..self.at + run]);
            self.at += run;
            if self.take(b'"').is_some() {
                return Some(out);
            }
            self.take(b'\\')?;
            let c = match self.peek()? {
                b'b' => '\u{8}',
                b'f' => '\u{C}',
                b'n' => '\n',
                b'r' => '\r',
                b't' => '\t',
                c @ (b'"' | b'\\' | b'/') => c as char,
                b'u' => {
                    self.at += 1;
                    out.push(self.escaped()?);
                    continue;
                }
                _ => return None,
            };
            self.at += 1;
            out.push(c);
        }
    }

    /// The character of `XXXX`, or of `XXXX\uXXXX`. Half of a pair is none.
    fn escaped(&mut self) -> Option<char> {
        let first = self.hex()?;
        if !(0xD800..0xDC00).contains(&first) {
            return char::from_u32(first);
        }
        self.take(b'\\')?;
        self.take(b'u')?;
        let second = self.hex()?;
        (0xDC00..0xE000)
            .contains(&second)
            .then(|| char::from_u32(0x10000 + ((first - 0xD800) << 10) + (second - 0xDC00)))?
    }

    fn hex(&mut self) -> Option<u32> {
        let mut n = 0;
        for _ in 0..4 {
            n = n * 16 + (self.peek()? as char).to_digit(16)?;
            self.at += 1;
        }
        Some(n)
    }
}
