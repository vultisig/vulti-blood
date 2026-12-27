Title: [ui.desktop] Content types and a message for file panels
Labels: enhancement

**Problem**
`OpenFileOptions` and `SaveFileOptions` filter by filename extension only. "Any image" then needs a list that is never complete. A panel also cannot say what the file is for: there is a title and a button label, but no message. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`content_types: Vec<str>` (such as `public.image` on macOS) beside `allowed_extensions`, and `message: Option<str>`.

**Alternatives**
A long list of extensions.
