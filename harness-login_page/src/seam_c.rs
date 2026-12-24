//! The C side of the seam (seam/login_page.h): the Rust reference exported
//! under the header's symbols, and [`CSeam`], which calls them.

use crate::{LoginPage, RustRef};
use vb_kit::{call_out, slice, write_out, VB_NONE};

/// # Safety
/// Each pointer and its length describe a valid buffer.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_login_page_normalize(
    address: *const u8,
    address_len: usize,
    site: *const u8,
    site_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(address), Some(site)) = (slice(address, address_len), slice(site, site_len)) else {
        return VB_NONE;
    };
    write_out(RustRef.normalize(address, site).as_deref(), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_login_page_open(
    host: *const u8,
    host_len: usize,
    login_url: *const u8,
    login_url_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(host), Some(url)) = (slice(host, host_len), slice(login_url, login_url_len)) else {
        return VB_NONE;
    };
    write_out(RustRef.open(host, url).as_deref(), out, out_cap)
}

/// # Safety
/// Each pointer and its length describe a valid buffer.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn vb_login_page_of_proposal(
    login_url: *const u8,
    login_url_len: usize,
    host: *const u8,
    host_len: usize,
    site: *const u8,
    site_len: usize,
    page_site: *const u8,
    page_site_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    let (Some(url), Some(host), Some(site), Some(page)) = (
        slice(login_url, login_url_len),
        slice(host, host_len),
        slice(site, site_len),
        slice(page_site, page_site_len),
    ) else {
        return VB_NONE;
    };
    write_out(RustRef.of_proposal(url, host, site, page).as_deref(), out, out_cap)
}

/// The reference called through its C symbols.
pub struct CSeam;

impl LoginPage for CSeam {
    fn normalize(&self, a: &[u8], s: &[u8]) -> Option<Vec<u8>> {
        call_out(|out, cap| unsafe {
            vb_login_page_normalize(a.as_ptr(), a.len(), s.as_ptr(), s.len(), out, cap)
        })
        .into_bytes()
    }

    fn open(&self, h: &[u8], u: &[u8]) -> Option<Vec<u8>> {
        call_out(|out, cap| unsafe {
            vb_login_page_open(h.as_ptr(), h.len(), u.as_ptr(), u.len(), out, cap)
        })
        .into_bytes()
    }

    fn of_proposal(&self, u: &[u8], h: &[u8], s: &[u8], p: &[u8]) -> Option<Vec<u8>> {
        call_out(|out, cap| unsafe {
            vb_login_page_of_proposal(
                u.as_ptr(), u.len(), h.as_ptr(), h.len(), s.as_ptr(), s.len(), p.as_ptr(), p.len(), out, cap,
            )
        })
        .into_bytes()
    }
}
