Title: [ui] macOS: receive dropped pictures that are not files
Labels: enhancement

**Problem**
A picture dragged from a web page, or taken with a phone through the system's "Import from iPhone" menu, has no path. A drop that delivers paths alone cannot carry it. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
Beside dropped paths, a handle to bytes in memory: `.PicturesDropped { pictures }` with `p.with_bytes(|b| ..)`. No temporary file is written.

**Alternatives**
Writing each picture to a temporary file and delivering its path. The app then has to know when to delete it.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #166 (files dropped onto a window).
