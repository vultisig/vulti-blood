//! Fields: each its length (u32, big-endian) and its bytes.

#[derive(Default)]
pub struct Fields(pub Vec<u8>);

impl Fields {
    pub fn of(name: &str) -> Self {
        Self::default().add(name)
    }
    pub fn push(&mut self, s: impl AsRef<[u8]>) {
        let s = s.as_ref();
        self.0.extend((s.len() as u32).to_be_bytes());
        self.0.extend(s);
    }
    pub fn add(mut self, s: impl AsRef<[u8]>) -> Self {
        self.push(s);
        self
    }
    pub fn num(self, n: impl ToString) -> Self {
        self.add(n.to_string())
    }
    pub fn list<S: AsRef<[u8]>>(mut self, all: &[S]) -> Self {
        self.push(all.len().to_string());
        all.iter().for_each(|s| self.push(s));
        self
    }
}

pub fn read(mut b: &[u8]) -> Vec<&[u8]> {
    let mut all = Vec::new();
    while b.len() >= 4 {
        let n = u32::from_be_bytes(b[..4].try_into().unwrap()) as usize;
        all.push(&b[4..4 + n]);
        b = &b[4 + n..];
    }
    assert!(b.is_empty(), "whole fields");
    all
}

pub fn text(b: &[u8]) -> &str {
    std::str::from_utf8(b).expect("UTF-8")
}
