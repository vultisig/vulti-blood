# Secret-flow check on the ML-DSA and ML-KEM ports

`annotate.py` copies a port to scratch and marks it; `mutants.py` runs the check on the copies.
The ports themselves are not changed. Findings: `../secret-lint.md`.

```sh
export BLOOD_STD_STORE=<store built by the fork's compiler> BLOOD_CACHE_DIR=<scratch>/cache
unset BLOOD_DB
python3 mutants.py <blood-dev> ../../../blood <scratch>     # about 90 s
```
