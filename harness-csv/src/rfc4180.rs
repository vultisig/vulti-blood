//! A strict RFC 4180 reader, written from the RFC's grammar and not from
//! csv.rs or its tests, to check that the output says what went in.
//!
//! Stricter than the RFC in nothing, looser in one thing: an unquoted field
//! may hold any character but `"`, `,`, CR and LF (the RFC allows printable
//! ASCII only).

/// Every record's fields, or where and why the text is not RFC 4180.
/// Every record must end in CRLF, the last one too.
pub fn read(text: &str) -> Result<Vec<Vec<String>>, String> {
    let mut records = Vec::new();
    let mut rest = text;
    let at = |rest: &str| text.len() - rest.len();
    while !rest.is_empty() {
        let mut record = Vec::new();
        loop {
            if let Some(body) = rest.strip_prefix('"') {
                // Quoted: up to the first quote that is not one of a pair.
                let mut value = String::new();
                let mut body = body;
                loop {
                    let q = body
                        .find('"')
                        .ok_or_else(|| format!("open quote at {}", at(rest)))?;
                    value.push_str(&body[..q]);
                    body = &body[q + 1..];
                    match body.strip_prefix('"') {
                        Some(next) => {
                            value.push('"');
                            body = next;
                        }
                        None => break,
                    }
                }
                record.push(value);
                rest = body;
            } else {
                let end = rest
                    .find(['"', ',', '\r', '\n'])
                    .ok_or_else(|| format!("no line end after {}", at(rest)))?;
                record.push(rest[..end].to_string());
                rest = &rest[end..];
            }
            if let Some(next) = rest.strip_prefix(',') {
                rest = next;
            } else if let Some(next) = rest.strip_prefix("\r\n") {
                rest = next;
                break;
            } else {
                return Err(format!("neither comma nor CRLF at {}", at(rest)));
            }
        }
        records.push(record);
    }
    Ok(records)
}

#[cfg(test)]
mod tests {
    use super::read;

    #[test]
    fn reads_and_refuses() {
        assert_eq!(
            read("a,\"b\"\"c,\r\n\",\r\n\"\",x\r\n").unwrap(),
            vec![vec!["a", "b\"c,\r\n", ""], vec!["", "x"]]
        );
        for bad in [
            "a",
            "a\n",
            "a\rb\r\n",
            "\"a",
            "\"a\"b\r\n",
            "a\"b\r\n",
            "\"a\"\n",
        ] {
            assert!(read(bad).is_err(), "{bad:?}");
        }
    }
}
