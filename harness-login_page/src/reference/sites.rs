//! `sites.rs`'s readers of IPv4 addresses, copied at the pin because they are
//! `pub(crate)` there: unchanged apart from visibility.

/// Whether browsers take `host` (lowercase, no trailing dot) for an IPv4
/// address or for nothing at all: the WHATWG URL standard's "ends in a
/// number" check.
pub fn ends_in_number(host: &str) -> bool {
    let last = host.rsplit('.').next().unwrap_or(host);
    !last.is_empty() && (last.bytes().all(|b| b.is_ascii_digit()) || ipv4_number(last).is_some())
}

/// The WHATWG IPv4 parser: one to four numbers, the last of them filling
/// the bytes that are left.
pub fn ipv4(host: &str) -> Option<std::net::Ipv4Addr> {
    let numbers: Vec<u64> = host.split('.').map(ipv4_number).collect::<Option<_>>()?;
    let (last, front) = numbers.split_last()?;
    if front.len() > 3 || front.iter().any(|n| *n > 255) || *last >= 1 << (32 - 8 * front.len()) {
        return None;
    }
    let ip = front
        .iter()
        .enumerate()
        .fold(*last, |ip, (i, n)| ip | n << (24 - 8 * i));
    u32::try_from(ip).ok().map(Into::into)
}

/// One number of an IPv4 address: hex after `0x` (`0x` alone is 0), octal
/// after `0`, otherwise decimal. One too large for 64 bits is too large.
fn ipv4_number(s: &str) -> Option<u64> {
    let (digits, radix) = match (s.strip_prefix("0x"), s.strip_prefix('0')) {
        (Some(hex), _) => (hex, 16),
        (None, Some(octal)) if !octal.is_empty() => (octal, 8),
        _ if s.is_empty() => return None,
        _ => (s, 10),
    };
    digits.chars().try_fold(0u64, |n, c| {
        let d = c.to_digit(radix)?;
        Some(n.saturating_mul(radix.into()).saturating_add(d.into()))
    })
}
