Title: [check] for Windows, a layer that calls `std.os.write_all` is refused unless `Stdio` and `Tty` are held (0.0.23 accepts it)
Labels: bug

**Problem**
A function that holds `std.os.Libc` and `std.sys.Fs` provides a layer whose operation writes to a descriptor. For `linux-x64` it builds. For `windows-x64` 0.0.27 (635fdfc3) refuses it in `access`:

```
[access] rejected service_wiring: cannot provide layer `capr.PutFile` in a non-entry function without holding its service: declare `needs { capr.Put }` on this function …
```

0.0.23 builds it for both targets. With both `std.sys.Stdio` and `std.sys.Tty` held it is accepted; with either alone it is not. So a write to any descriptor counts as console access. `std.os.write_raw_all` goes through `std.rt.win_write_all`, which takes the console path for descriptors 1 and 2 only.
The message names neither capability, so the cause is hard to find, and the same source passes `blood check` on Linux.

**Reproduce**
`blood build capr.main --release --emit ir --target windows-x64 -o out`, on a Linux host.

```blood
namespace capr;

service Put {
    fn put(raw: i32, bytes: [u8]) fails { std.os.Errno };
}

layer PutFile: Put needs { std.os.Libc } {
    fn put(raw: i32, bytes: [u8]) fails { std.os.Errno } { std.os.write_raw_all(raw, bytes)? }
}

fn save(raw: i32) needs { std.os.Libc, std.sys.Fs } fails { std.os.Errno } {
    provide { PutFile } { Put.put(raw, b"x")? }
}

fn main() -> u8 {
    provide { std.os.Libc, std.sys.SystemFs } {
        try { save(7i32)?; 0u8 } catch { std.os.Errno { .. } => 1u8 }
    }
}
```

`package.blood`:
```blood
Package {
    name: "capr"
    version: "0.1.0"
    caps: [.Fs, .Stdio]
    ffi: Ffi { symbols: [] }
}
```

**Proposed behavior**
The same answer for every target: what `std.os.write_all` does with a console on Windows is not the caller's reach. Or, where it is meant, a message that names the missing capabilities.

**Alternatives**
`std.sys.Fs.write_all(fd, bytes)` in the layer, with `needs { std.sys.Fs }`: accepted for both targets.
