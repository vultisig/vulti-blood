# The Android card reader in Blood (`blood/pkg_ocr`)

2026-12-27, Linux x86-64, the tables below with Blood 0.0.22 as upstream ships it; all but the broken copies run again on the fork's 0.0.23 ("On the fork"). App: `vultisig/vulti` at `3f6bfc16`. An experiment; nothing ships.

**It reads the same.** 74 made-up cards, licences and passport pages, 331 lines: every line is what the app's own `PaddleOcr.kt` gives with the real ONNX Runtime 1.32.0 behind it. **It is no slower on this machine in any row, and up to twice as fast. A phone has not been tried**, and that is the one that counts.

## What it is

"Scan card" and "Scan ID" read text with two open networks (PaddleOCR PP-OCRv3: one finds words, one reads each), run by Microsoft's ONNX Runtime. The port takes ONNX Runtime's place and `PaddleOcr.kt`'s. It reads the app's own files, `det.ort`, `rec.ort` and `en_dict.txt`, unchanged; they stay 11.5 MB of data.

| File | |
|---|---|
| `file.blood`, `model.blood` | the .ort file: a FlatBuffer, every offset checked; the steps put in an order that works |
| `merge.blood` | steps that follow one another done in one walk, same sums |
| `gemm.blood`, `conv.blood`, `wino.blood` | products and convolutions |
| `steps.blood`, `run.blood` | the other operations; the run |
| `image.blood`, `ocr.blood` | the photo made smaller and cut; boxes, letters, lines |
| `seam.blood` | C functions |

2,500 lines with comments. `ocr.Reader.new(det, rec, dict)` once in the app's life, then `reader.lines(rgba, w, h)`: an UPRIGHT photo's pixels, at most 3200 on its longer side to do as the app does. Decoding the JPEG and turning it stay the platform's. It needs `std.tasks.Tasks`.

## Runs

| What | Result |
|---|---|
| Photos, two seeds: the app's own Kotlin and the real networks against the port (`lines.sh`) | 74 of 74 the same, 331 lines |
| Boxes, letters and lines on random cases against the app's own functions, two seeds (`parts.py`) | 80,000: 26,621 maps with 35,903 boxes, 26,617 readings, 26,762 groupings; **0 different** |
| Finding, numbers against the original's, 120 inputs in random sizes (`networks.py`) | 29,871,104 numbers, largest distance 1.4e-4, mean under 1e-8 |
| Reading, the same | 177,607 numbers, largest 7.1e-6; another best letter: 0 times |
| Threads 1, 2, 3, 4, 7 | the same bits |
| Damaged model files, two seeds (`damaged.py`) | 28,000: 14,248 refused, 13,752 answered with numbers, **0 traps** |
| What was read, or runs of the photo's pixels, left in memory (`left.sh`), 24 photos, 1 and 3 threads | 220 texts and 1,248 runs looked for, 0 found; the control finds them |
| Broken copies (`broken.py`) | 28 of 28: 27 caught, one that is still right not |
| Its own tests | 5 of 5 |

**The numbers are not the same bit for bit, and cannot be.** Float sums depend on their order. 1.4e-4 is what the original differs from ITSELF by: the same network read from `det.onnx` in place of `det.ort`, same input, same machine, up to 1.7e-4. Without Winograd's method the port's distance is the same.

## Speed

Turn about in one process against ONNX Runtime 1.32.0 from PyPI, Xeon 2.1 GHz. That build picks AVX-512 there; Blood builds for Haswell (AVX2). Medians; the machine is shared and swings by half, so read the ratios.

| | 1 thread: port, original, ratio | 4 threads |
|---|---|---|
| find words, 960 x 608 | 143, 171 ms, **0.79** | 69, 79 ms, **0.89** |
| find words, 736 x 960 | 148, 215, **0.78** | 85, 90, **0.89** |
| read a word 64 wide | 5.8, 10.0, **0.60** | 5.4, 5.6, **0.97** |
| 160 wide | 11.7, 23.7, **0.50** | 8.7, 11.2, **0.76** |
| 320 wide | 17.3, 36.8, **0.47** | 13.3, 20.4, **0.65** |
| 960 wide | 68, 145, **0.47** | 32, 49, **0.67** |
| 16 whole photos: all of the port against the original's networks ALONE | 353, 383, **0.89** | 155, 155, **0.98** |
| reading both files, once | 12.9, 15.1, **0.85** | 12.5, 18.2, **0.69** |

Rows near 1.00 (0.97, 0.98) are ties.

What made it fast: products in the processor's vectors (65 a nanosecond); Winograd's method for the large 3 x 3 convolutions; steps merged; room used again; and **687,801 of the reading network's weights and 5,904 of the finding one's are denormal** (1e-40 and the like, left by training), each a hundred times slower to multiply. The port takes weights nearer to zero than 1e-30 as zero.

## On the fork (`vulti/all-0.0.23`, `ee537182`)

Builds as it is. The same counts: 74 photos and 331 lines the same; 80,000 parts, 0 different; the networks' largest distance 1.4e-4 and 7.1e-6; the same bits on 1, 2, 3, 4 and 7 threads; 28,000 damaged files, 0 traps; memory 0 found on one thread and on three; own tests 5 of 5.
Speed: one thread 0.48 to 0.83 by network, whole photos 0.91; four threads 0.64 to 0.98, whole photos **1.00, a tie** (its middle half 0.94 to 1.13: this machine cannot tell them apart). 658,064 bytes stripped.

## Size

The library here is 674,792 bytes stripped, Blood's runtime with it, 344,927 compressed; built for size (`--opt s`) 484,520, not measured for speed. The original is about 3.1 MB on arm64 by the app's document. Two processors, so no ratio; the arm64 build will say.

## Not the same, or not known

- **Making the photo smaller** is Android's Skia in the app and this package's own here, by the usual rule (between the four nearest pixels). Skia is not on this machine, so in the photo runs BOTH sides use that rule. Last-bit differences of the picture on a phone are to be expected, and may once in a while change a letter in a bad photo.
- **Words are read several at a time**, one after another in the app. Same answer.
- An error, a photo too large or a broken model is a failure here, no lines in the app; the caller turns one into the other.
- Text and pixels are wiped; the app does not wipe them.
- The photos are drawn, not photographed. How well the networks read real cards is as in the app and was not looked at.

## For a phone, next

1. Build for `android-arm64` (the Android session has the NDK) and run `lines` on `sample.jpg` there: "DRIVER LICENCE", "4111 1111 1111 1111", "JOHN SMITH", "EXP 08/29".
2. **Speed on arm64 is open.** The fair original is ONNX Runtime on the same processor. An Apple silicon Mac can do it: `checks/packages/ocr/speed.py` as it is, with `pip install onnxruntime==1.32.0 numpy pillow` in a scratch environment and the port built there. An emulator says nothing.

## For the Mac

An Apple silicon Mac: NEON against NEON, the fair speed test for a phone. `$V` the app's clone, `$O` a scratch folder, `$F` a folder with some plain .ttf files (Arial, Helvetica, Courier New and the like). In a scratch Python environment, from this repository's root:

```sh
export ORT_DISABLE_TELEMETRY=1
pip install onnxruntime==1.32.0 numpy pillow
(cd blood/pkg_ocr && blood build . --emit cdylib --release -o $O/libocr.so)
mkdir $O/photos && python3 checks/packages/ocr/photos.py $O/photos 1 24 $V/android/vault/src/androidTest/assets/sample.jpg $F
BLOOD_THREADS=1 python3 checks/packages/ocr/speed.py $V $O/libocr.so $O/photos
BLOOD_THREADS=4 python3 checks/packages/ocr/speed.py $V $O/libocr.so $O/photos
python3 checks/packages/ocr/networks.py $V $O/libocr.so 1 60
```

Every line that comes out is wanted.

## Commands

`$V` the app's clone, `$O` a scratch folder; Python with `onnxruntime`, `numpy`, `pillow`; `ORT_DISABLE_TELEMETRY=1`.

```sh
cd checks/packages/ocr
./build.sh $V $O
./lines.sh $V $O 1 24; ./lines.sh $V $O 2 50
python3 parts.py $V $O 1 40000; python3 networks.py $V $O/libocr.so 1 60; python3 threads.py $V $O/libocr.so
python3 damaged.py $V $O/libocr.so 1 7000; ./left.sh $V $O/libocr.so $O/photos-1
python3 broken.py $V $O
BLOOD_THREADS=4 python3 speed.py $V $O/libocr.so $O/photos-1
```

## Downloaded

| What | From | SHA-256 |
|---|---|---|
| onnxruntime 1.32.0, cp313, manylinux_2_28_x86_64 | PyPI | `02ea12a28c069ea8510093d95a7f6ff8126bfd9fc5c0d3381c03b80fb2b424ba` |

Already on the machine: onnxruntime 1.29.0 (the first runs), numpy, Pillow, kotlinc, Java 17.
