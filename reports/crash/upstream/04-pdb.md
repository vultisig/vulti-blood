# `--symbols` writes nothing for Windows

`build_line_tables_target` is true for ELF and Mach-O only; `windows-x64` objects have no `.debug$S` and no PDB comes
out. Wish: CodeView and `/DEBUG` at the link, so that `dbghelp`, Windows Error Reporting and our own symbol files work.
