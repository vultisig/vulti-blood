# PDF pages on the desktop: what the app asks of PDFBox, and what would serve instead

2026-12-27. READ in the released app at `3f6bfc16`; nothing here was built or run.

**What it is for.** "Open" on a PDF kept in the vault: its pages, one under another, to look at. No text is taken out, nothing is filled in, signed, printed or written. `desktop/.../core/PdfPages.kt`, 47 lines, is all of it:

| Call | Why |
|---|---|
| `Loader.loadPDF(bytes)` | from the decrypted bytes in memory: no copy on disk. A PDF with a password throws, and Open says "No preview. Use Export" |
| `numberOfPages`, `getPage(i).cropBox`, `.rotation` | a page's place in the scroll before it is drawn |
| `PDFRenderer.renderImageWithDPI(i, 110, RGB)` | a page as pixels; a page that cannot be drawn is left out |

**The input is anyone's.** A file may come from someone else through a shared vault. So whatever draws it is the most exposed parser in the desktop app; the app's own `docs/DEPENDENCIES.md` says so of PDFBox.

**On the other systems it is the platform's**: PDFKit on Apple, `PdfRenderer` on Android. Nothing of it ships there.

**What a port would be.** Not the 47 lines but what is under them: the file format with its repairs for broken files, seven stream filters (JPEG, JPEG 2000, JBIG2 and fax among them), four kinds of font with their hinting and encodings, colour spaces, shadings, blending, and a rasteriser. PDFBox with fontbox is well over 100,000 lines of Java (my estimate; not counted). A small port that draws "most" PDFs would show some pages wrong without saying so, which in a vault of contracts and scans is worse than no preview.

**The smallest honest thing, in order:**

1. **Windows: the system draws it.** `Windows.Data.Pdf` is part of Windows 10 and 11: from a stream in memory, page sizes, a page to an image. The same bargain as on Apple and Android, nothing shipped. Called from Blood through COM; the Windows session would have to try it.
2. **Linux: the desktop's own library when it is there.** `libpoppler-glib.so.8` or `libmupdf`, loaded when a PDF is opened, as the app loads libsecret today: `poppler_document_new_from_bytes`, `poppler_page_get_crop_box`, `poppler_page_render` into a cairo image in memory. Common, not certain, on a desktop. Without it: the app's own words, "No preview. Use Export". Poppler is GPL: loaded from the system and not shipped with the app; whether that is enough is the owner's question, not mine.
3. **Either way in a process of its own**, without files or network, the bytes in by a pipe and pixels out: a hostile PDF then meets no vault. The released app does not do this.

**For the owner:** is a preview that depends on the system's library right for Linux (2), or should the Linux package carry one (pdfium, BSD-3, some 5 MB: from memory, not measured)? My advice is 2.
