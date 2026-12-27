#!/usr/bin/env python3
"""check-secret.py <compiler dir> <out dir>: what a crash leaves of a marked secret, in stderr and in a core
file, for the probe as built and hardened (secret/harden.c). Needs a core_pattern that is a plain name."""
import glob, os, resource, shutil, subprocess, sys
V, O = map(os.path.abspath, sys.argv[1:3])
here = os.path.dirname(os.path.abspath(__file__))
pat = open('/proc/sys/kernel/core_pattern').read().strip()
assert not pat.startswith(('|', '/')), 'core_pattern is not a plain name'
shutil.rmtree(O, ignore_errors=True)
shutil.copytree(f'{here}/secret/exe', f'{O}/src')
subprocess.run(['clang', '-shared', '-fPIC', f'{here}/secret/harden.c', '-o', f'{O}/harden.so', '-ldl'], check=True)
resource.setrlimit(resource.RLIMIT_CORE, (resource.RLIM_INFINITY,) * 2)
env = dict(os.environ, BLOOD_TOOLCHAIN_AUTO='0', BLOOD_OFFLINE='1', BLOOD_STD_STORE=f'{V}/std-store', BLOOD_CACHE_DIR=f'{O}/cache')
bad = 0
for cc in ('own', 'clang'):
    e = dict(env, BLOOD_RELEASE_CC='clang') if cc == 'clang' else env
    subprocess.run([f'{V}/blood', 'build', 'crash_secret.main', '--release', '-o', f'{O}/{cc}'], cwd=f'{O}/src', env=e, check=True, capture_output=True)
    for mode in (1, 2, 3):
        stack = bytes((i * 37 + 101 ^ mode) & 0xff for i in range(32))
        heap = bytes((i * 91 + 17 ^ mode) & 0xff for i in range(32))
        told = {1: f'index {stack[0] + 100} ', 2: f'addr=0x{int.from_bytes(stack[:5], "little"):x}', 3: None}[mode]
        for how in ('as-built', 'hardened'):
            d = f'{O}/{cc}.{mode}.{how}'
            os.mkdir(d)
            r = subprocess.run([f'{O}/{cc}'] + ['a'] * mode, cwd=d, capture_output=True,
                               env=dict(os.environ, **({'LD_PRELOAD': f'{O}/harden.so'} if how == 'hardened' else {})))
            cores = [open(f, 'rb').read() for f in glob.glob(f'{d}/core*')]
            out = r.stdout + r.stderr
            whole = any(s in out or s.hex().encode() in out for s in (stack, heap))
            derived = bool(told) and told.encode() in out
            in_core = [n for n, s in (('stack', stack), ('heap', heap)) if any(s in c for c in cores)]
            print(f'{cc} mode {mode} {how}: exit {r.returncode}, printed {len(out)} bytes, whole secret printed {whole}, '
                  f'value made from it printed {derived}, cores {len(cores)}, secret in core: {",".join(in_core) or "none"}')
            if how == 'hardened' and (out or cores): bad += 1
print(f'hardened runs that left something: {bad} of 6')
# The same calls made by the Blood program itself (off/exe), nothing preloaded.
shutil.copytree(f'{here}/off/exe', f'{O}/src-off')
off = 0
for cc in ('own', 'clang'):
    e = dict(env, BLOOD_RELEASE_CC='clang') if cc == 'clang' else env
    subprocess.run([f'{V}/blood', 'build', 'crash_off.main', '--release', '-o', f'{O}/{cc}.off'], cwd=f'{O}/src-off', env=e, check=True, capture_output=True)
    for mode in (1, 2, 3):
        d = f'{O}/{cc}.{mode}.off.d'
        os.mkdir(d)
        r = subprocess.run([f'{O}/{cc}.off'] + ['a'] * mode, cwd=d, capture_output=True)
        out, cores = r.stdout + r.stderr, glob.glob(f'{d}/core*')
        print(f'{cc} mode {mode} from Blood: exit {r.returncode}, printed {len(out)} bytes, cores {len(cores)}')
        if out or cores or r.returncode != (101 if mode == 1 else 11): off += 1
print(f'runs hardened from Blood that left something: {off} of 6')
sys.exit(bad != 0 or off != 0)
