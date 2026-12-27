# Frost: what signing leaves in registers, 0.0.23 beside the fork on 0.0.25

`lambda c s`, at the return of `frost.sign`: registers that hold a part of it / bytes of it. The same in all six sets of inputs. Nothing on the stack in either.

| Build | Upstream's own 0.0.23 | Fork on 0.0.25 |
|---|---|---|
| default | 2 / 8 | 2 / 8 |
| x86-64 | 1 / 8 | 1 / 8 |
| clang | 2 / 8 | 2 / 8 |
| clang-x86-64 | 1 / 8 | 1 / 8 |
