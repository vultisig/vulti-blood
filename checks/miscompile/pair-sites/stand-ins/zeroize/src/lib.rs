//! Stand-in: writes zeros, with no promise that the compiler keeps them. For a test of
//! results only, never for a test of wiping.
pub trait Zeroize { fn zeroize(&mut self); }
macro_rules! plain { ($($t:ty),*) => { $(impl Zeroize for $t { fn zeroize(&mut self) { *self = Default::default() } })* } }
plain!(u8, u16, u32, u64, usize, i8, i16, i32, i64, f32, f64, bool);
impl<T: Zeroize, const N: usize> Zeroize for [T; N] { fn zeroize(&mut self) { self.iter_mut().for_each(T::zeroize) } }
impl<T: Zeroize> Zeroize for [T] { fn zeroize(&mut self) { self.iter_mut().for_each(T::zeroize) } }
impl<T: Zeroize> Zeroize for Vec<T> { fn zeroize(&mut self) { self.iter_mut().for_each(T::zeroize); self.clear() } }
pub struct Zeroizing<T: Zeroize>(T);
impl<T: Zeroize> Zeroizing<T> { pub fn new(t: T) -> Self { Zeroizing(t) } }
impl<T: Zeroize> Drop for Zeroizing<T> { fn drop(&mut self) { self.0.zeroize() } }
impl<T: Zeroize> std::ops::Deref for Zeroizing<T> { type Target = T; fn deref(&self) -> &T { &self.0 } }
impl<T: Zeroize> std::ops::DerefMut for Zeroizing<T> { fn deref_mut(&mut self) -> &mut T { &mut self.0 } }
