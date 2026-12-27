# Build id only with `--symbols`; `--symbols` changes a program's code

1. An ELF release without `--symbols` is linked `--build-id=none`, so it cannot be matched to anything later. Wish: an
   id always.
2. A small program's `.text` is 125,360 bytes without `--symbols` and 92,896 with it (0.0.23, built-in back end; our
   library's `.text` keeps its size). Wish: `--symbols` adds debug and unwind data and changes no instruction, or says
   what it changes.
