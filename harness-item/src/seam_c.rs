//! The Rust reference behind the C symbols of seam/item.h, and the
//! caller's side of the same functions ([`CSeam`]).

use crate::reference::RustRef;
use crate::ItemOps;
use vb_kit::{call_out, slice, write_out, VB_NONE};

macro_rules! export0 {
    ($($name:ident $op:literal),*) => {$(
        /// # Safety
        /// As seam/item.h: `out` valid for `cap` bytes.
        #[no_mangle]
        pub unsafe extern "C" fn $name(out: *mut u8, cap: usize) -> i32 {
            write_out(RustRef.run($op, &[]).as_deref(), out, cap)
        }
    )*};
}

macro_rules! export1 {
    ($($name:ident $op:literal),*) => {$(
        /// # Safety
        /// As seam/item.h: `a` valid for `a_len` bytes, `out` for `cap`.
        #[no_mangle]
        pub unsafe extern "C" fn $name(a: *const u8, a_len: usize, out: *mut u8, cap: usize) -> i32 {
            let Some(a) = slice(a, a_len) else { return VB_NONE };
            write_out(RustRef.run($op, &[a]).as_deref(), out, cap)
        }
    )*};
}

macro_rules! export2 {
    ($($name:ident $op:literal),*) => {$(
        /// # Safety
        /// As seam/item.h: each input valid for its length, `out` for `cap`.
        #[no_mangle]
        pub unsafe extern "C" fn $name(
            a: *const u8, a_len: usize, b: *const u8, b_len: usize, out: *mut u8, cap: usize,
        ) -> i32 {
            let (Some(a), Some(b)) = (slice(a, a_len), slice(b, b_len)) else { return VB_NONE };
            write_out(RustRef.run($op, &[a, b]).as_deref(), out, cap)
        }
    )*};
}

export0!(vb_item_kinds "kinds", vb_item_constants "constants");
export1!(
    vb_item_kind "kind",
    vb_item_card_network "card_network",
    vb_item_json "json",
    vb_item_photos "photos",
    vb_item_id_name "id_name",
    vb_item_photo_label "photo_label",
    vb_item_display_title "display_title",
    vb_item_auto_title "auto_title",
    vb_item_search_text "search_text",
    vb_item_wifi_qr "wifi_qr",
    vb_item_from_wifi_qr "from_wifi_qr"
);
export2!(vb_item_field "field", vb_item_with_photos "with_photos");

pub type Fn0 = unsafe extern "C" fn(*mut u8, usize) -> i32;
pub type Fn1 = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
pub type Fn2 = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;

/// A seam function of any of the three shapes.
#[derive(Clone, Copy)]
pub enum SeamFn {
    F0(Fn0),
    F1(Fn1),
    F2(Fn2),
}

impl SeamFn {
    /// # Safety
    /// `out` must be valid for `cap` bytes, and the function the shape's.
    pub unsafe fn call(self, a: &[&[u8]], out: *mut u8, cap: usize) -> i32 {
        match self {
            SeamFn::F0(f) => f(out, cap),
            SeamFn::F1(f) => f(a[0].as_ptr(), a[0].len(), out, cap),
            SeamFn::F2(f) => f(a[0].as_ptr(), a[0].len(), a[1].as_ptr(), a[1].len(), out, cap),
        }
    }
}

pub fn own(op: &str) -> SeamFn {
    use SeamFn::*;
    match op {
        "kinds" => F0(vb_item_kinds),
        "constants" => F0(vb_item_constants),
        "kind" => F1(vb_item_kind),
        "card_network" => F1(vb_item_card_network),
        "json" => F1(vb_item_json),
        "field" => F2(vb_item_field),
        "photos" => F1(vb_item_photos),
        "with_photos" => F2(vb_item_with_photos),
        "id_name" => F1(vb_item_id_name),
        "photo_label" => F1(vb_item_photo_label),
        "display_title" => F1(vb_item_display_title),
        "auto_title" => F1(vb_item_auto_title),
        "search_text" => F1(vb_item_search_text),
        "wifi_qr" => F1(vb_item_wifi_qr),
        "from_wifi_qr" => F1(vb_item_from_wifi_qr),
        _ => panic!("no operation {op}"),
    }
}

/// The reference through its own C exports.
pub struct CSeam;

impl ItemOps for CSeam {
    fn run(&self, op: &str, a: &[&[u8]]) -> Option<Vec<u8>> {
        let f = own(op);
        call_out(|out, cap| unsafe { f.call(a, out, cap) }).into_bytes()
    }
}
