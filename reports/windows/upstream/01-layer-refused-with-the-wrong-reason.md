Title: A layer that uses a function its target lacks is refused at `provide`, for another reason

**Problem**
With 0.0.23 (f3fc22cb) and `--target windows-x64`, a layer whose body calls `std.os.save_atomic`, which Windows lacks, is not refused where it calls it. The program's `main` is, for providing the layer:
```
[access] rejected service_wiring: cannot provide layer `bis.Folder` in a non-entry function without holding its service: declare `needs { bis.Disk }` on this function (...)
```
`main` is the entry, and nothing names `save_atomic` or the target. In a program of 60,000 lines the cause was found by halving.

**To reproduce**
```blood
namespace bis
pub service Disk { fn write(name: str) -> bool; }
pub layer Folder(move root: str): Disk needs { std.os.Libc } {
    fn write(name: str) -> bool { try { std.os.save_atomic("$root/$name", [1u8])?; true } catch { _ => false } }
}
pub fn main() -> u8 {
    provide { std.sys.Host, std.os.Libc } { provide { Folder("x") } { if Disk.write("a") { 0 } else { 1 } } }
}
```
`blood build bis.main` builds on Linux; with `--target windows-x64` it gives the message above.

**Expected**
The refusal at the call, naming the function and its targets, as `foreign symbol 'poll' is @target(...) and reachable on x86_64-pc-windows-msvc` does.
