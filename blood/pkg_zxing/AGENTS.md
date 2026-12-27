QR codes and PDF417 after ZXing 3.5.3, as the Vulti apps call it: `zxing.Reader` reads, `zxing.write` makes codes.
"None found" must agree with ZXing too: the odd-looking rules are ZXing's own, keep them.
`tables.blood` is made by `checks/packages/zxing/gen/tables.py`; do not edit it.
After a change run `blood test`, then `read.sh`, `data.sh`, `draw.sh` and `broken.py` in `checks/packages/zxing`.
What was read is secret: wipe it on every way out (`left.py` looks).
