# `--strip-blame` refuses `--symbols`

"--strip-blame cannot combine with --symbols". So names can leave the binary only if there is no symbol file at all,
and a caught library trap then reads `in ? (expr -1)`, which nothing can resolve. For our own testing we then cannot
test the binary we ship and know where it trapped.

Wish: allow both, each trap site carrying a small id that the symbol file maps back to function, file and line.
(`.blood_blame` and its records are about 0.35 to 0.5 MB of a 5.5 MB library of ours.)
