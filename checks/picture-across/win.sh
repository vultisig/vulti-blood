#!/bin/bash
# win.sh PROGRAMS OUT      on a real Windows, in Git Bash: the pictures of pictures/ read by its own decoder, six made here and read again, and those as JPEG for the others, in OUT. TEST KEYS ONLY.
set -u; here=$(cd "$(dirname "$0")" && pwd); x=$(cd "$1" && pwd)/cross.exe; mkdir -p "$2/given" "$2/own" "$2/back"; o=$(cd "$2" && pwd); bad=0
cat > "$o/turn.ps1" <<'P'
param($from, $to, $as); $ErrorActionPreference = 'Stop'; Add-Type -AssemblyName System.Drawing
Get-ChildItem $from -File | Where-Object { $_.Extension -in '.jpg', '.png', '.bmp' } | ForEach-Object {
    $p = New-Object System.Drawing.Bitmap $_.FullName; $b = New-Object System.Drawing.Bitmap $p.Width, $p.Height, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $r = New-Object System.Drawing.Rectangle 0, 0, $p.Width, $p.Height; $s = $p.LockBits($r, 'ReadOnly', 'Format24bppRgb'); $d = $b.LockBits($r, 'WriteOnly', 'Format24bppRgb'); $a = New-Object byte[] ($s.Stride * $p.Height)
        [System.Runtime.InteropServices.Marshal]::Copy($s.Scan0, $a, 0, $a.Length); [System.Runtime.InteropServices.Marshal]::Copy($a, 0, $d.Scan0, $a.Length); $p.UnlockBits($s); $b.UnlockBits($d) }
    if ($as -eq 'bmp') { $b.Save("$to\$($_.Extension.Substring(1))-$($_.BaseName).bmp", [System.Drawing.Imaging.ImageFormat]::Bmp) }
    else { $e = New-Object System.Drawing.Imaging.EncoderParameters 1; $e.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), ([long]$as)
        $b.Save("$to\$($_.BaseName -replace '^bmp-').jpg", ([System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }), $e) }
    $p.Dispose(); $b.Dispose() }
P
turn() { powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$o/turn.ps1")" "$(cygpath -w "$1")" "$(cygpath -w "$2")" "$3" || bad=1; }
w() { cygpath -m "$1"; }
turn "$here/pictures" "$o/given" bmp; echo "given, read here:"; "$x" read "$(w "$o/given")" | tr -d '\r'; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
"$x" write "$(w "$o/own")" windows 0 6 | tr -d '\r' | tee "$o/back/numbers.txt"; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
echo "made here, read here:"; "$x" read "$(w "$o/own")" | tr -d '\r'; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
# Windows' decoder reads no PPM: a BMP of it first.
"$(command -v python || command -v python3)" - "$(w "$o/own")" <<'P'
import pathlib, struct, sys
for p in pathlib.Path(sys.argv[1]).glob('*.ppm'):
    _, size, _, px = p.read_bytes().split(b'\n', 3); w, h = map(int, size.split()); row = (3 * w + 3) // 4 * 4; out = bytearray(row * h)
    for y in range(h):
        s = px[3 * w * y:3 * w * (y + 1)]; r = bytearray(row); r[0:3 * w:3], r[1:3 * w:3], r[2:3 * w:3] = s[2::3], s[1::3], s[0::3]; out[row * (h - 1 - y):row * (h - y)] = r
    p.with_suffix('.bmp').write_bytes(b'BM' + struct.pack('<IHHI', 54 + len(out), 0, 0, 54) + struct.pack('<IiiHHIIiiII', 40, w, h, 1, 24, 0, len(out), 2835, 2835, 0, 0) + out); p.unlink()
P
turn "$o/own" "$o/back" 90; ls -l "$o/back"; [ "$(ls "$o/back"/*.jpg | wc -l)" = 6 ] || bad=1
echo "made here, through a JPEG of 90, read here:"; mkdir -p "$o/again"; turn "$o/back" "$o/again" bmp; "$x" read "$(w "$o/again")" | tr -d '\r'; [ "${PIPESTATUS[0]}" = 0 ] || bad=1; exit $bad
