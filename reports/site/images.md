# The landing page's images made lighter (decision 49)

Branch `site-images` of the app's repository, commit
`aa1912d891c9c8d813ea99a96323590a8911017c`, on `main` at `a3fccfd`. The site
is published from `main` (`.github/workflows/pages.yml`, GitHub Pages). No pull
request. Only files in `site/` changed.

## Result

Bytes of all the pictures of one page, one colour scheme, everything scrolled
into view (logo included):

| Page | Before | After (AVIF) | After (PNG fallback) |
|---|--:|--:|--:|
| index.html, light | 3,778,758 | 508,650 (−87 %) | 2,974,844 |
| index.html, dark | 3,700,806 | 514,178 (−86 %) | 2,835,179 |
| docs.html, light | 1,982,034 | 323,337 (−84 %) | 1,571,267 |
| docs.html, dark | 1,948,383 | 329,245 (−83 %) | 1,453,683 |

The folder `site/`: 10,010,124 before, 8,807,867 after. It shrinks little,
because the PNGs stay beside the AVIFs.

## What was done

- 24 screenshots used in pages: an AVIF beside each PNG, in the `<picture>`,
  the PNG as fallback. 4:4:4 colour; quality 80, and 70 for the `ios-key*`
  photographs. iPhone pictures keep 690 × 1500 (exactly 3x of their widest,
  230). Mac pictures go to 520 × 720 (over 3x of 142). That is more than the 2x
  asked, so that phones with 3x displays lose nothing.
- The iPhone PNGs are tagged gamma 2.2. Without care the dark AVIFs came out
  up to about 10 levels off; what a browser shows for the PNG is now in the
  AVIF's pixels.
- 25 PNGs recompressed without loss (same pixels, same colour tags; Exif and
  XMP dropped). Same names: the apps fetch some of them through `help.json`.
- Three PNGs left byte for byte: `logo.png`, `ios-locked-light.png`,
  `ios-vault-light.png`. `scripts/shots/pictures.json` holds a hash of them, as
  the share image's source, and the release check fails if they change.
- `docs.html` has one extra `<source media="not all">`, never used by a browser,
  and one comment: `scripts/build-help.py` takes the first source as the apps'
  dark picture, so that has to stay the PNG. `help.json` is unchanged.
- Width, height and lazy loading were already on every screenshot.

## Pixel differences

Chromium, whole page, before against after, 1x. Levels are of 255, the largest
of the three channels. No page changed in size or layout.

| Page, width, scheme | Pixels | Any | Over 2 | Over 8 | Over 16 | Largest |
|---|--:|--:|--:|--:|--:|--:|
| index 1440 light | 18,491,040 | 1,020,221 | 18,401 | 8 | 0 | 13 |
| index 1440 dark | 18,491,040 | 1,043,082 | 23,879 | 10 | 0 | 10 |
| index 390 light | 8,523,450 | 655,572 | 9,728 | 4 | 0 | 10 |
| index 390 dark | 8,523,450 | 676,471 | 12,332 | 6 | 0 | 10 |
| docs 1440 light | 69,589,440 | 567,390 | 6,466 | 6 | 0 | 9 |
| docs 1440 dark | 69,589,440 | 571,133 | 9,450 | 6 | 0 | 10 |
| docs 390 light | 30,800,640 | 789,598 | 22,272 | 64 | 0 | 15 |
| docs 390 dark | 30,800,640 | 793,946 | 27,327 | 63 | 0 | 14 |
| privacy, terms, audit, c, google: all | | 0 | 0 | 0 | 0 | 0 |

- "Any" is mostly AVIF's rounding of flat colours by 1 level.
- Control: two renders of the old site differ by up to 52 pixels (index 390 dark).
- At 3x, the pictures alone (56.8 million pixels): 2,595 over 16, 2 over 32,
  largest 37. One light and one dark pair were also compared by eye: no
  difference seen.
- The PNG fallback (the old pages over the recompressed PNGs) matches the old
  render, but for the same 52 pixels as the control.
- `release-check.py before v26.9`, `pictures.py`, `claims.py`: same answers as on
  `main`, nothing wrong. The advisory lookup could not run on either (network).

## Not done, and to know

- **Before the next retake**: `scripts/shots/take.sh` writes only the PNGs. The
  AVIFs would stay old and the pages would show old screenshots. It needs a
  step that makes the AVIFs; it is outside `site/`, so it was not touched.
- `pictures.py lint` does not know `.avif`, so nothing would notice stale ones.
- `setup-light.png` and `setup-dark.png` (660,035 bytes now) are in no page.
  Recompressed, not deleted.
- `logo.png` (61,912) could be 26,606 without loss, with the new hash recorded
  in `pictures.json`; the two iPhone PNGs above would also shrink.
- Seen in Chromium only, not Safari or Firefox. Browsers without AVIF get the PNG.
- `audit.html` is built by a script outside `site/` and has only the logo: unchanged.

## Tools

Already on the machine: Python Pillow 13.0.0 (AVIF, PNG), ImageMagick 6 (PNG),
Playwright's Chromium. Nothing was downloaded.

## Every image

Bytes. "Shown" is the widest in CSS pixels, over windows of 390 to 1440.

| Image | Pixels | Shown | PNG before | PNG after | AVIF |
|---|---|--:|--:|--:|--:|
| logo.png | 512×512 | 84 | 61,912 | 61,912 | – |
| og.png | 1200×630 | link preview | 339,896 | 279,915 | – |
| img/ios-card-dark.png | 690×1500 | 230 | 157,517 | 109,805 | 25,388 |
| img/ios-card-light.png | 690×1500 | 230 | 163,136 | 111,465 | 24,894 |
| img/ios-code-dark.png | 690×1500 | 230 | 111,411 | 78,391 | 14,709 |
| img/ios-code-light.png | 690×1500 | 230 | 120,023 | 84,472 | 15,413 |
| img/ios-files-dark.png | 690×1500 | 230 | 158,307 | 95,882 | 17,129 |
| img/ios-files-light.png | 690×1500 | 230 | 172,568 | 106,949 | 17,226 |
| img/ios-health-dark.png | 690×1500 | 230 | 225,824 | 166,964 | 39,517 |
| img/ios-health-light.png | 690×1500 | 230 | 227,634 | 166,889 | 38,177 |
| img/ios-key-dark.png | 690×1500 | 230 | 489,151 | 418,831 | 56,537 |
| img/ios-key-light.png | 690×1500 | 230 | 493,930 | 419,611 | 54,665 |
| img/ios-keypick-dark.png | 690×1500 | 230 | 1,483,625 | 1,211,050 | 154,902 |
| img/ios-keypick-light.png | 690×1500 | 230 | 1,486,492 | 1,209,370 | 154,673 |
| img/ios-locked-dark.png | 690×1500 | 230 | 93,014 | 63,010 | 12,269 |
| img/ios-locked-light.png | 690×1500 | 230 | 96,191 | 96,191 | 11,350 |
| img/ios-login-dark.png | 690×1500 | 230 | 192,027 | 137,768 | 32,794 |
| img/ios-login-light.png | 690×1500 | 230 | 198,542 | 139,781 | 32,063 |
| img/ios-settings-dark.png | 690×1500 | 230 | 206,093 | 149,347 | 36,219 |
| img/ios-settings-light.png | 690×1500 | 230 | 210,948 | 150,873 | 36,045 |
| img/ios-unlock-dark.png | 690×1500 | 230 | 128,320 | 86,327 | 18,946 |
| img/ios-unlock-light.png | 690×1500 | 230 | 119,271 | 79,694 | 18,591 |
| img/ios-vault-dark.png | 690×1500 | 184 | 236,218 | 163,837 | 28,534 |
| img/ios-vault-light.png | 690×1500 | 184 | 237,902 | 237,902 | 28,414 |
| img/setup-dark.png | 1040×1440 | in no page | 448,280 | 278,341 | – |
| img/setup-light.png | 1040×1440 | in no page | 587,818 | 381,694 | – |
| img/vault-dark.png | 1040×1440 | 142 | 157,387 | 92,055 | 15,322 |
| img/vault-light.png | 1040×1440 | 142 | 190,209 | 109,735 | 15,227 |
| **Total** | | | **8,793,646** | **6,688,061** | **899,004** |
