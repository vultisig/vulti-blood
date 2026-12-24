# Blood modules

One folder per ported module, named as in `vulti-core/src`. Empty until
the Blood toolchain is installed and phase 1 starts.

Each module exports the C symbols of its header in `../seam/` and nothing
else. No module here handles vault secrets before phase 3 (see
`../PHASES.md`).
