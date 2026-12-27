// Darwin's C functions as the drop-in's runtime calls them, which Linux has otherwise. In each target with the drop-in.
import Foundation

@discardableResult
func memset_s(_ p: UnsafeMutableRawPointer, _ room: Int, _ c: Int32, _ n: Int) -> Int32 { explicit_bzero(p, n); return 0 }
/// Darwin's end-of-thread function gets a pointer that is never nil.
func pthread_key_create(_ k: UnsafeMutablePointer<pthread_key_t>, _ end: @escaping @convention(c) (UnsafeMutableRawPointer) -> Void) -> Int32 {
    Foundation.pthread_key_create(k, unsafeBitCast(end, to: (@convention(c) (UnsafeMutableRawPointer?) -> Void).self))
}
func autoreleasepool<T>(_ body: () throws -> T) rethrows -> T { try body() }
/// Is this number of a JSON text a `true` or `false`? (Wire.swift)
func CFBooleanGetTypeID() -> UInt { 21 }
func CFGetTypeID(_ n: NSNumber) -> UInt { ["c", "B"].contains(String(cString: n.objCType)) ? 21 : 22 }
/// For a library that is loaded, not linked: never asked here.
struct Dl_info { var dli_fname: UnsafePointer<CChar>?, dli_fbase: UnsafeMutableRawPointer? }
func dladdr(_ p: UnsafeRawPointer, _ i: UnsafeMutablePointer<Dl_info>) -> Int32 { 0 }
