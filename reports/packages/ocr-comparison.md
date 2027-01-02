# Vulti OCR comparison

The 64 synthetic images cover payment cards, IDs, passport text and short documents. Each batch uses two layouts per category and four variants per layout. These samples are correlated. They have no glare, holograms or complex backgrounds. Both passport layouts use the same example document number and dates. The validation batch changes several fields, the tilt direction, blur and scaling while retaining the template families.

The development batch used originals, 4° rotation, Gaussian blur at radius 2.2 and a downsample to 480 × 300 followed by enlargement. Validation used originals, −3° rotation, radius 1.6 and 560 × 350. All files are 1280 × 800. The first digit of each file stem selects the layout and the second selects the variant in that order.

I ran the bundled Latin recognizer from com.google.mlkit text-recognition 16.0.1 in a separate Android 36 ARM64 emulator app. I ran Vulti's English PP-OCRv3 models with Blood in release mode on macOS ARM64 before and after the change. I verified that every PNG decoded to the RGBA bytes used for Blood. Runtime, battery use and memory are outside this comparison. The scores measure raw OCR output before parsing or validation.

Character error rate sums Levenshtein distances in returned reading order and divides by the number of reference characters. Case and whitespace are ignored. Punctuation, including passport filler characters, counts. Missing text counts as deletions. Exact means zero edits across the sample.

| Batch | Original Blood | Tuned Blood | Google ML Kit |
|---|---:|---:|---:|
| Development, 2,504 characters | 204 errors (8.15%) | 74 (2.96%) | 93 (3.71%) |
| Validation, 2,492 characters | 279 errors (11.20%) | 103 (4.13%) | 105 (4.21%) |
| Both, 4,996 characters | 483 errors (9.67%) | 177 (3.54%) | 198 (3.96%) |

| Validation only, eight images each | Original Blood | Tuned Blood | Google ML Kit |
|---|---:|---:|---:|
| Payment cards | 0.56% | 0.56% | 0% |
| IDs | 0% | 0% | 0% |
| Passport text | 30.92% | 11.27% | 11.61% |
| Documents | 0% | 0% | 0.13% |

The two-error validation difference is too small to declare a winner. The biggest improvement came from estimating line slope on a connected text region and straightening the recognition crop of long tilted lines. On the development set one more document character was wrong after tuning. On validation, 6 of 8 second passport lines were present exactly with tuned Blood and 2 of 8 with Google. Filler and name errors still require human review. One card had two dots inserted by Blood. The application parser now accepts single dots between groups of four digits and still requires a valid Luhn checksum.
