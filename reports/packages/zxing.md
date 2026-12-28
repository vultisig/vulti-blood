# ZXing in Blood (`blood/pkg_zxing`)

2026-12-27, Linux x86-64, Blood 0.0.22 as upstream ships it and the fork's 0.0.23. App: `vultisig/vulti` at `3f6bfc16`. An experiment; nothing ships.

**It reads the same texts, finds nothing where ZXing finds nothing, and draws the same modules**, in every case tried, but for three rare Asian character sets it does not have yet, and for emoji, which it draws and ZXing refuses. **Each call takes 0.11 to 0.53 of the original's time** on this machine, the JVM warmed up. A phone has not been tried.

## What it is

The app uses ZXing 3.5.3 (Apache-2.0) in eight ways. All are here, each with its second and third tries:

| Call | The app's | Reads |
|---|---|---|
| `Reader.camera` | `QrScanner.kt` | a QR code in a camera frame's luminance |
| `Reader.picture` | `Gallery.kt`, `readQr` | a chosen picture: QR, or else PDF417 |
| `Reader.key` | `PictureCodec.kt`, `qrText` | a QR code in an emergency key's picture |
| `Reader.desktop`, `Reader.all` | `QrCodes.kt` | the desktop's: one, or every one |
| `Reader.licence` | `Pdf417.kt` | the PDF417 of a licence, upright or on its side |
| `write.compact` | `QrCodes.matrix`, `QrArt.kt` | makes the code shown, in as few bits as ZXing finds |
| `write.plain` | `NsdAdvertiser.kt`, `qrBitmap` | makes the pairing screen's |

`zxing.Reader.new()` once, then any call. Pixels are four bytes each, the fourth not looked at. 4,400 lines, 1,100 of them tables made from ZXing's sources and the JDK's character sets (`gen/`).

## Runs

The original is the jar from Maven Central under the app's OWN `Pdf417.kt` and `QrCodes.kt`, unchanged; the calls whose files need Android are copied, a few lines each. The desktop's `decodePdf417` does the same as `Pdf417.kt` and was not run by itself.

| What | Result |
|---|---|
| Pictures, eight seeds, each through six calls (`read.sh`) | 4,800 pictures, 28,800 answers: 9,371 texts and 19,422 times none, **0 different**; 7 counted apart (below) |
| Pictures of a phone's size (`photos.py`) | 8, 48 answers, 0 different |
| Pictures near one a fuzzer found, whose grid runs to infinity (`near.py`), two seeds | 3,000, 18,000 answers, 0 different. **It had stopped the port** (a trap; ZXing says none): mended on 28 December, all pictures above run again |
| What lies behind the pictures: made-up QR bits, PDF417 codewords and QR blocks, broken in many ways, four seeds (`data.sh`) | 120,000: 118,392 the same, **0 different**; 1,608 ask for a character set the port has not |
| Codes made: links, 2FA, Wi-Fi, digits, Japanese, any letter, on all four levels, four seeds (`draw.sh`) | 12,000: 11,736 drawn by both, every module the same, 37 none by both, **0 different**; 227 with emoji drawn by the port alone, and ZXing reads all 227 back |
| Noise, half-codes, sizes that lie, buffers beside unreadable memory (`hostile.py`), two seeds | 24,000: **0 traps**. It found one, a row length near 2^64; mended |
| Texts, or runs of the picture's brightness, left in memory (`left.py`) | 116 calls: 1,206 pieces of text and 606 runs looked for, 0 found; 48 codes made, 624 pieces, 0 found; the control finds all |
| Broken copies (`broken.py`) | 40 of 40: 39 caught, one that is still right not |
| Its own tests, the app's `Pdf417Test.kt` among them | 6 of 6 |

The pictures are drawn: codes of ZXing's own writers (QR of every level and many sizes and sets, PDF417 with licences and other texts), turned, tilted, mirrored, blurred, noisy, dim, coloured, torn, cut off, several at once, and pictures of nothing. About a third hold a text that reads: the rest is where "none" had to agree.

Three rare things that agreeing took: ZXing reads a pixel beside a row as another row's; among equal votes for a codeword Java's `HashMap` order decides; and where ZXing runs into an error of its own (past an array's end) its callers stop where "none found" would have gone on.

## Speed

| | 75 drawn pictures: port, original, ratio | 8 photos |
|---|---|---|
| camera | 36.8, 70.2 ms, **0.52** | 74, 212 ms, **0.35** |
| Android picture | 99.8, 296.6, **0.34** | 137, 256, **0.53** |
| emergency key's picture | 28.7, 111.0, **0.26** | 57, 223, **0.26** |
| desktop picture | 60.0, 399.1, **0.15** | 103, 958, **0.11** |
| every code | 83.4, 553.7, **0.15** | 146, 1,295, **0.11** |
| licence | 231.8, 773.7, **0.30** | 301, 1,303, **0.23** |

No single picture was slower in any row; the worst was 0.88. A camera frame of 1920 x 1080 takes 3.8 ms, the original 7.6. Making a code: **0.31** over 1,000 texts (3 of them slower).

Turn about on one shared machine (Xeon 2.1 GHz) that swings by half: read the ratios. The drawn pictures are 60 to 1,500 pixels wide; the photos are 1920 x 1080, 2000 x 1500 and 4032 x 3024. In the row "Android picture" the original is held to the two kinds of code the port reads.

What made it fast: rows of pixels compared 32 at a time, runs walked by words of 32 bits, the nearest PDF417 symbol sought in vectors, a symbol kept in one number.

## On the fork (`vulti/all-0.0.23`, `ee537182`)

Builds as it is. All runs above but the broken copies again: the same counts, 0 different, 0 traps, 0 found in memory. Reading 0.15 to 0.34 on the drawn pictures, no picture slower; making a code 0.34 (of 1,000, slower on 20 texts, all with emoji, where ZXing gives up and the port makes a code). 398,488 bytes stripped.

## Size

The library is 414,168 bytes stripped with Blood's runtime and the checks' C functions, 217,881 compressed; built for size (`--opt s`) 303,640, not measured for speed. The original's jar is 607,650 bytes, before Android's shrinker takes out what the app does not call, so this is no ratio.

## Not the same, or not known

- **Three character sets are not read yet: Big5, GB 18030 (with GB 2312's own QR mode) and EUC-KR.** A code that NAMES one gives none here and a text in ZXing. Nothing the app makes uses them. They stay in the plan, last (decided by the coordinating session), with tables as small as can be and shared with any the app carries; the bytes are to be measured then.
- **`Reader.picture` reads QR and PDF417 only.** In 7 of 4,800 pictures the original found a code of another kind in the noise; those are counted apart.
- **Emoji** (any character past U+FFFF) go into a shown code as UTF-8 bytes, like other letters. ZXing's compact writer throws there.
- **Java's rules for broken text** (how many replacement signs) are the JDK's here. Android has its own; codes with broken text may differ there by a sign.
- The order in which a PDF417 sign asks its neighbours two rows away never mattered in any picture, so no run checks it. It was compared by reading.
- Pixels, modules, codewords and texts are wiped; the app does not wipe them.
- arm64 and a phone have not been tried. Nothing here depends on the processor but the speed.

## Commands

`$V` the app's clone, `$O` a scratch folder; a JDK, `kotlinc`, Python with `numpy` and `pillow`.

```sh
cd checks/packages/zxing
./build.sh $V core-3.5.3.jar $O
./read.sh $O 1 600          # pictures: seed, how many; the same with 2, 3, 4
./data.sh $O 1 30000        # what lies behind them
./draw.sh $O 1 3000 time    # codes made
export PYTHONPATH=$PWD
python3 hostile.py $O/libzxing.so 1 6000
python3 near.py ../../fuzz/found/modules/far-point $O/near-1 1 1500
java -cp $O/zx.jar:$O/original.jar com.vulti.checks.MainKt read $O/near-1/list $O/near-1/answers; python3 read.py $O/libzxing.so $O/near-1
python3 left.py $O/libzxing.so $O/pictures-1 0 20
python3 broken.py $O        # needs the runs above
ls $O/pictures-1/*.raw | awk 'NR%8==0' > $O/pictures-1/some; python3 speed.py $O $O/pictures-1
python3 -I photos.py $O/pictures-1/codes $O/photos 1; python3 speed.py $O $O/photos
```

| Downloaded | From | SHA-256 |
|---|---|---|
| `core-3.5.3.jar` | Maven Central, SHA-1 as published there | `8d8064c1636fdaef7189dd9055c7d59950a8940a12f2293956446ec3c109fd82` |
| `core-3.5.3-sources.jar` | Maven Central; its SHA-1 file could not be fetched | `f983454400d73652ad5236413ba7eba48072e042982a84b10e1468506f4b28ae` |
