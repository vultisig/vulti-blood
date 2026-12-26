//! The parity harness of `login_page` (seam/login_page.h): the Rust
//! reference, called directly ([`RustRef`]) and through its C exports
//! ([`CSeam`]), and the Blood library ([`BloodSeam`]).

pub mod blood;
pub mod gen;
pub mod reference;
pub mod released;
pub mod seam_c;
pub mod vectors;

pub use blood::BloodSeam;
pub use seam_c::CSeam;

/// The seam's operations. Inputs are bytes, as they cross the seam; a
/// result is the output with its tag byte, `None` for `VB_NONE`.
pub trait LoginPage {
    fn normalize(&self, address: &[u8], site: &[u8]) -> Option<Vec<u8>>;
    fn open(&self, host: &[u8], login_url: &[u8]) -> Option<Vec<u8>>;
    fn of_proposal(&self, login_url: &[u8], host: &[u8], site: &[u8], page_site: &[u8]) -> Option<Vec<u8>>;
}

/// Vulti's own code at the pin.
pub struct RustRef;

fn text(b: &[u8]) -> Option<&str> {
    std::str::from_utf8(b).ok()
}

fn given(s: &str) -> Option<&str> {
    (!s.is_empty()).then_some(s)
}

fn tagged(r: Option<String>) -> Vec<u8> {
    match r {
        None => vec![0],
        Some(s) => {
            let mut v = Vec::with_capacity(s.len() + 1);
            v.push(1);
            v.extend_from_slice(s.as_bytes());
            v
        }
    }
}

impl LoginPage for RustRef {
    fn normalize(&self, address: &[u8], site: &[u8]) -> Option<Vec<u8>> {
        let (address, site) = (text(address)?, text(site)?);
        Some(tagged(vulti_core::login_page::normalize_login_url(address, site)))
    }

    fn open(&self, host: &[u8], login_url: &[u8]) -> Option<Vec<u8>> {
        let (host, login_url) = (text(host)?, text(login_url)?);
        Some(tagged(vulti_core::login_page::open_url(host, given(login_url))))
    }

    /// Looks both sites up itself, as Vulti does: `site` and `page_site`
    /// are only checked to be UTF-8.
    fn of_proposal(&self, login_url: &[u8], host: &[u8], site: &[u8], page_site: &[u8]) -> Option<Vec<u8>> {
        let (login_url, host) = (text(login_url)?, text(host)?);
        text(site)?;
        text(page_site)?;
        let entry = vulti_core::vault::Entry {
            host: host.to_owned(),
            login_url: given(login_url).map(str::to_owned),
            ..Default::default()
        };
        Some(tagged(reference::login_page::of_proposal(&entry)))
    }
}

/// What the caller of `of_proposal` passes for the two sites: Vulti's
/// `site_of_login` of the entry's host and `normalize_host` of the login
/// page's host, empty where there is none.
pub fn sites(login_url: &str, host: &str) -> (String, String) {
    let site = vulti_core::sites::site_of_login(host).unwrap_or_default();
    let page = reference::login_page::parse(login_url, reference::login_page::Source::Given)
        .and_then(|p| vulti_core::sites::normalize_host(&p.host).ok())
        .unwrap_or_default();
    (site, page)
}
