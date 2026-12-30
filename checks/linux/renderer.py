"""Build tiny synthetic ELF pairs. No execution, GPU, SDK or root access."""
from pathlib import Path
from subprocess import run
import sys
from tempfile import TemporaryDirectory


gate = Path(__file__).resolve().parents[2] / "linux/pkg/renderer.py"
good = "void wgpuFirst(void) {} void wgpuSecond(void) {}"
one = "void wgpuFirst(void) {}"
client = """
extern void wgpuFirst(void);
extern void wgpuSecond(void);
extern void wgpuOptional(void) __attribute__((weak));
int main(void) {
    wgpuFirst(); wgpuSecond();
    if (wgpuOptional) wgpuOptional();
    return 0;
}
"""


def compile_c(path, source, *flags):
    run(["cc", "-x", "c", "-", "-o", path, *flags], input=source, text=True, check=True)


with TemporaryDirectory(prefix="renderer checks ") as temp:
    root = Path(temp)
    app, library = root / "app", root / "libwgpu_native.so"

    def expect(error=None):
        p = run([sys.executable, gate, app, library], capture_output=True, text=True)
        assert p.returncode == (1 if error else 0), p.stderr
        if error:
            assert "Cannot package" in p.stderr and error in p.stderr, p.stderr

    def link(name, *flags):
        compile_c(library, good, "-shared", "-fPIC", "-Wl,-soname," + name, *flags)
        compile_c(app, client, "-L" + temp, "-lwgpu_native")

    link("libwgpu_native.so")
    expect()
    for source in (one, one + " int wgpuSecond;", one + " void wgpuSecondStub(void) {}",
                   one + ' __attribute__((visibility("hidden"))) void wgpuSecond(void) {}'):
        compile_c(library, source, "-shared", "-fPIC")
        expect("lacks 1 of 2 required functions, including wgpuSecond")
    library.write_bytes(b"invalid")
    expect("Cannot package")
    version = root / "version"
    version.write_text("DEMO_1 { global: wgpu*; };")
    rule = "-Wl,--version-script=" + str(version)
    compile_c(library, good, "-shared", "-fPIC", rule)
    expect()  # Unversioned imports can use default exports.
    link("libwgpu_native.so", rule)
    expect()
    compile_c(library, good, "-shared", "-fPIC")
    expect("wgpuFirst@DEMO_1")
    for name in ("libwgpu_native.so.2", "/tmp/example/libwgpu_native.so"):
        link(name)
        expect("package provides libwgpu_native.so")
    link("libother.so")
    expect("without a dependency")
    compile_c(app, good + client)
    expect()  # No dynamic wgpu imports.

print("Linux renderer linkage checks passed")
