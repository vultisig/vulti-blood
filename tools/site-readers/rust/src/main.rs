#![allow(dead_code)]
type Result<T>=std::result::Result<T,Error>; #[derive(Debug)] enum Error{BadHost}
pub fn normalize_host(host: &str) -> Result<String> {
    let h = host.trim();
    let h = h.strip_suffix('.').unwrap_or(h).to_ascii_lowercase();
    // IP literals have no registrable domain and must never go through the
    // suffix list, or 10.0.1.10 and 192.168.1.10 would share a slot.
    let bare = h
        .strip_prefix('[')
        .and_then(|s| s.strip_suffix(']'))
        .unwrap_or(&h);
    if let Ok(ip) = bare.parse::<std::net::IpAddr>() {
        return Ok(ip.to_string());
    }
    let valid = !h.is_empty()
        && h.len() <= 253
        && h.split('.').all(|label| {
            !label.is_empty()
                && label
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || b == b'-')
        });
    if !valid {
        return Err(Error::BadHost);
    }
    if h.contains('.') && ends_in_number(&h) {
        return Ok(ipv4(&h).map_or(h, |ip| ip.to_string()));
    }
    let Some(site) = psl::domain_str(&h) else {
        return Ok(h);
    };
    // The list knows no deeper suffix here, so a customer's name is whole.
    let whole = SHARED_HOSTING.contains(&site) && h.strip_suffix(site) != Some("www.");
    Ok(if whole { h } else { site.to_owned() })
}

pub const SHARED_HOSTING: &[&str] = &[
    "amazonaws.com",
    "atlassian.net",
    "auth0.com",
    "glitch.me",
    "okta.com",
    "sharepoint.com",
    "squarespace.com",
    "tumblr.com",
    "weebly.com",
    "windows.net",
    "wordpress.com",
    "zendesk.com",
];
pub(crate) fn ends_in_number(host: &str) -> bool {
    let last = host.rsplit('.').next().unwrap_or(host);
    !last.is_empty() && (last.bytes().all(|b| b.is_ascii_digit()) || ipv4_number(last).is_some())
}

fn ipv4(host: &str) -> Option<std::net::Ipv4Addr> {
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

fn main(){
 let d=std::env::args().nth(1).unwrap(); let r=|f:&str| std::fs::read_to_string(format!("{d}/{f}")).unwrap();
 let (i,k,s)=(r("in.txt"),r("k.txt"),r("s.txt"));
 let (i,k,s):(Vec<&str>,Vec<&str>,Vec<&str>)=(i.split_terminator('\n').collect(),k.split_terminator('\n').collect(),s.split_terminator('\n').collect());
 assert_eq!((i.len(),i.len()),(k.len(),s.len()));
 let site=|x:&str| if x=="\u{1}nil"{None}else{normalize_host(x).ok()};
 let mut n=[0usize;4]; let mut ex:std::collections::BTreeMap<&str,Vec<String>>=Default::default();
 for ((i,k),s) in i.iter().zip(&k).zip(&s){ let (a,b)=(site(k),site(s));
  let c=match(&a,&b){(x,y) if x==y=>{n[0]+=1;continue},(Some(_),None)=>{n[1]+=1;"kotlin only"},(None,Some(_))=>{n[2]+=1;"swift only"},_=>{n[3]+=1;"different site"}};
  let v=ex.entry(c).or_default(); if v.len()<400{v.push(format!("{i:?} kotlin {a:?} swift {b:?}"));} }
 println!("cases {} same {} kotlin-only {} swift-only {} different-site {}",i.len(),n[0],n[1],n[2],n[3]);
 for (c,v) in &ex{println!("-- {c}"); let step=(v.len()/14).max(1); for x in v.iter().step_by(step).take(14){println!("{x}");}}
 for h in "github.io gitlab.io pages.dev workers.dev vercel.app netlify.app herokuapp.com web.app firebaseapp.com appspot.com blogspot.com wordpress.com cloudfront.net amazonaws.com azurewebsites.net windows.net glitch.me repl.co replit.app replit.dev ngrok.io ngrok-free.app onrender.com fly.dev myshopify.com".split(' '){
  let a=normalize_host(&format!("a.{h}")).unwrap(); let b=normalize_host(&format!("b.{h}")).unwrap(); if a==b {println!("SHARED_SITES not separated: {h} {a}")} }
 println!("shared-sites check done; IDN {:?} 0xfffffffff {:?}",normalize_host("b\u{fc}cher.de"),normalize_host("a.0xfffffffff"));
}