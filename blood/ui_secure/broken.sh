#!/bin/sh
# Wrong copies of the toolkit: each has one line changed, and one of its tests must notice.
#   BLOOD_SRC=<clone of vultisig/blood at vulti/ui-secure, with no changes> broken.sh [name...], or note-all
set -eu
here=$(cd "$(dirname "$0")" && pwd); : "${BLOOD_SRC:?}"; unset BLOOD_STD_STORE
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
# A cache for each folder would stay on the disk otherwise.
export BLOOD_CACHE_DIR="${BLOOD_CACHE_DIR:-$work/cache}"
(cd "$BLOOD_SRC" && git archive HEAD) | tar -xf - -C "$work"
cd "$work"; git init -q .; echo cache > .git/info/exclude; echo log >> .git/info/exclude; git add -A; git -c user.name=x -c user.email=x@example.invalid commit -qm x
bad=0
again() { BLOOD_NO_VERDICT_CACHE=1 "$@" > log 2>&1; }
broke() { # name, file, perl expression, test file
    [ -z "$names" ] || case " $names " in *" $1 "*) ;; *) case "$names" in "${1%%-*}-all") ;; *) return 0 ;; esac ;; esac
    git checkout -q -- .
    perl -0pi -e "$3" "$2"
    git diff --quiet && { echo "FAIL $1: the line to break was not found"; bad=1; return 0; }
    # What a copy leaves behind may by chance be written over before the search comes by: up to three runs.
    if blood test "$4" > log 2>&1 && again blood test "$4" && again blood test "$4"; then echo "FAIL $1: not noticed"; bad=1
    elif grep -q 'refused=0' log; then
        # Only a failed line of the test counts: a run that was cut short notices nothing.
        at=$(grep -m1 -oE 'pkg/ui/[a-z0-9_]*_tests.blood:[0-9]+' log || true)
        if [ -n "$at" ]; then echo "PASS $1: $at"; else echo "FAIL $1: it ended without a failed line"; tail -5 log; bad=1; fi
    else echo "FAIL $1: it does not compile"; grep -m3 rejected log; bad=1; fi
}
names=$*
R=pkg/ui/secret_residue_tests.blood T=pkg/ui/secret_tests.blood S=pkg/ui/secret.blood F=pkg/ui/slab/field.blood
broke no-wipe-on-clear    $S 's/(fn secret_cell_clear\(mut c: SecretCell\) \{\n)    std\.mem\.volatile_zero\(mut c\.room\)\n/$1/' $R
broke no-wipe-of-inlet    $S 's/(    c\.lines\.edit\([^\n]*\n)    std\.mem\.volatile_zero\(mut c\.inlet\)\n/$1/' $R
broke no-wipe-of-commit   $F 's/(std\.num\.min<u64>\(got, buf\.len\(\)\)\], lines\)\n)    std\.mem\.volatile_zero\(mut buf\)\n/$1/' $R
broke no-wipe-of-paste    $F 's/(else \{ 0u64 \}\n)    std\.mem\.volatile_zero\(mut buf\)\n/$1/' $R
broke no-wipe-of-scratch  pkg/ui/window/shell.blood 's/std\.crypto\.Wipe\.wipe_in_place\(mut sh\.secret_scratch\) \}/sh.secret_scratch.clear() }/' $R
broke no-wipe-of-deleted  $S 's/        std\.mem\.volatile_zero\(mut rest\)\n/        let _ = rest\n/' $R
broke secret-in-tree      pkg/ui/view.blood 's/let dots = secret_filler\(len\)/let dots = t.with_bytes(|b: [u8]| -> str { std.text.from_utf8_lossy(b[from.to_u64()..(from + len).to_u64()]) }) ?? ""/' $T
broke composes            $F 's/    if f\.secret is \.Some\(_\) \{ return w\.eph\.clear_preedit\(\) \}\n//' $T
broke not-secure          $F 's/shown\.ime_cursor\.active = ui\.IME_SECURE/shown.ime_cursor.active = 1u32/' $T
broke text-to-input-method $F 's/if f\.secret is \.None \&\& !is_secure_node\(decl, f\.node\) \{/if true {/' $T
broke not-described       pkg/ui/view.blood 's/    v\.describe_secure_field\(label\)\n(    v\.fields\[last\]\.by_word = reveal\n)/$1/' $T
broke measured-in-order   pkg/ui/view.blood 's/(    let one: \[u8; 1\] = \[32u8\]\n)    for c in 32u8\.\.127u8 \{[^\n]*\n/$1/' $T
broke dots-though-revealed pkg/ui/gpu/encode.blood 's/push_revealed\(decl, i\.to_u32\(\), al_enum, tr\.w \/ zoom, wide_field, zoom, \(tr\.y - run_tr\.y\) \/ zoom, shown_run, mut fb\)/false/' $T
broke secret-into-caches  pkg/ui/gpu/encode.blood 's/\(run\.align & 0xFCu8\) \| RUN_SECRET/run.align \& 0xFCu8/' $T
M=pkg/ui/text/measure_cache.blood
broke stops-not-the-hosts $M 's/        if good \{ l\.x = move xs \}\n/        let _ = good\n/' $T
broke stops-of-old-text   $M 's/ \|\| l\.rev != text\.rev\(\)//' $T
broke no-wipe-of-shaped   $M 's/(l\.face, bytes\.view_of\(\), mut xs\)\n)        std\.crypto\.Wipe\.wipe_in_place\(mut buf\)\n/$1/' $R
broke set-cuts-it          $S 's/    if bytes\.len > SECRET_CAP \{ fail \.TooLong \}\n/    if bytes.len > 1024u64 { t.set(bytes[0u64..1024u64])?; return }\n/' $T
broke set-drops-lines      $S 's/(        for k in 0u64\.\.bytes\.len \{ b\.cells\[i\]\.room\[k\] = )bytes\[k\] \}/$1if bytes[k] == 10u8 { 32u8 } else { bytes[k] } }/' $T
broke no-wipe-when-grown   $S 's/(\{ more\[k\] = v\[k\] \}\n)    std\.mem\.volatile_zero\(mut v\)\n/$1/' $R
broke enter-not-taken      pkg/ui/step.blood 's/                \.Enter => field\.row_h > 0\.0\n                \.Tab/                .Enter => false\n                .Tab/' $T
broke rows-into-caches     pkg/ui/secret_rows.blood 's/while whole && g\.ascii/while g.ascii/' $T
broke caret-out-of-view    pkg/ui/step.blood 's/            if reveal_row_caret[^\n]*\n//' $T
broke lines-half-counted   pkg/ui/secret_rows.blood 's/    if start == from && first > 0u64 \{ first -= 1u64[^\n]*\n//' $T
broke words-of-the-dots    pkg/ui/slab/field.blood 's/\.Word => if f\.by_word \{/.Word => if false {/' $T
broke words-behind-dots    pkg/ui/slab/field.blood 's/if !f\.by_word \|\| \(!word/if (!word/' $T
broke column-forgotten     pkg/ui/slab/field.blood 's/\{ goal\.x \} else \{ col \}/{ col } else { col }/' $T
broke drag-selects-nothing pkg/ui/step.blood 's/let selected = ui\.engine\.drag_field_select\(mut w, x\)/let selected = false/' $T
broke draws-every-row      pkg/ui/routing/reveal.blood 's/s\.pieces\(b, lo, hi, /s.pieces(b, 0u64, 9999u64, /' $T
broke dot-of-its-own       pkg/ui/routing/reveal.blood 's/        w\.slab\.v\.decl\.secrets\.push\(ui\.engine\.SecretRun \{ at: f\.secret_at, len: 0u32[^\n]*\n//' $T
broke stale-change        $S 's/rev != b\.cells\[i\]\.line\.rev/rev > b.cells[i].line.rev/' $T
broke height-tells-rows    pkg/ui/view.blood 's/    push_extra_mark\(mut v, ui\.engine\.MARK_IN_VIEW[^\n]*\n//' $T
broke gone-when-scrolled   pkg/ui/a11y.blood 's/    ui\.Rect\.new\(area\.x, area\.y, area\.w, std\.num\.min<f32>\(area\.h, row_h\)\)/    let _ = row_h\n    seen/' $T
broke always-spoken        pkg/ui/view.blood 's/(value_at: f\.secret_at, value_len: )if spoken \{ t\.len\(\)\.to_u32\(\) \} else \{ 0u32 \}(\n    \}\n(?:    v\.no_tab_stop\(\)\n)?\}\n\nfn secret_editor)/$1t.len().to_u32()$2/' $T
broke lines-can-be-typed   pkg/ui/view.blood 's/f\.read_only = \(read_only && !held\) \|\| /f.read_only = /' $T
# Texts of frames gone by.
L=pkg/ui/window/forget.blood B=pkg/ui/slab/memo.blood
broke memos-keep-words     $B 's/        std\.crypto\.Wipe\.wipe_in_place\(mut e\.decl\.bytes\)\n//' $R
broke unused-memos-keep    $B 's/\n        wipe_memos\(mut m, true\)\n(        m\.entries)/\n$1/' $R
broke draft-keeps-words    $L 's/    w\.draft\.wipe_texts\(\)\n//' $R
broke longer-frame-before  $L 's/    std\.crypto\.wipe_spare\(mut w\.slab\.v\.decl\.bytes\)\n//' $R
broke tree-before-stays    pkg/ui/a11y.blood 's/    std\.crypto\.Wipe\.wipe_in_place\(mut a\.was\.bytes\)\n//' $R
broke longer-tree-before   pkg/ui/a11y.blood 's/    std\.crypto\.wipe_spare\(mut a\.curr\.bytes\)\n//' $R
broke still-fading         pkg/ui/step.blood 's/            if w\.forgets \{ w\.motion\.pref = \.Instant \}\n//' $R
broke fades-stay           $L 's/    std\.crypto\.wipe_spare\(mut s\.fade_bytes\)\n//; s/    std\.crypto\.Wipe\.wipe_in_place\(mut w\.slab\.prev\.fade_bytes\)\n//' $R
broke measured-labels-stay $L 's/    w\.slab\.laid\.wipe_measured\(\)\n//' $R
broke measured-widths-stay $L 's/    w\.(slab\.v|draft)\.measure\.wipe_old_texts\(\)\n//g' $R
broke composition-stays    $L 's/    std\.crypto\.wipe_spare\(mut w\.eph\.preedit_bytes\)\n//' $R
broke copied-text-stays    $L 's/    if !w\.clipboard_dirty [^\n]*\n//' $R
broke left-block-unwiped   std/crypto/secret.blood 's/(    next\.push_bytes\(v\.view_of\(\)\)\n)    std\.rt\.crypto_volatile_zero_vec_u8\(mut v\)\n/$1/' $R
broke left-labels-unwiped  pkg/ui/host/layout.blood 's/(    for e in m\.entries \{ next\.push\(e\) \}\n)    m\.wipe\(\)\n/$1/' $R
broke window-keeps-words   pkg/ui/window/shell.blood 's/    sh\.core\.fb\.text\.clear\(\)\n(    sh\.core\.ime_text)/$1/' $R
# The editor of notes.
N=pkg/ui/rich_tests.blood K=pkg/ui/rich.blood Q=pkg/ui/rich_rows.blood J=pkg/ui/slab/rich_field.blood
broke note-hidden-shown      $Q 's/        if s\.hidden \|\| s\.from == s\.to \{/        if s.from == s.to {/' $N
broke note-caret-in-hidden   $K 's/    if !rich_off\(s\.more\[i\]\.looks, k\) \{ return to \}/    if k == k { return to }/' $N
broke note-mark-not-passed   $K 's/        if to < old \&\& old <= end \&\& from > 0u64 \{ return s\.snap\(from - 1u64\) \}\n//' $N
broke note-code-block-stops  $K 's/    while i < s\.at\.len\(\) \&\& s\.at\[i\]\.carry != carry \{/    while i < 0u64 {/' $N
broke note-half-a-line-break $K 's/    if start == lo \&\& first > 0u64 \&\& s\.text\[lo - 1u64\] == 13u8 [^\n]*\n//' $N
broke note-all-lines-again   $K 's/(        if ask \{\n)/        s.more[i].laid.ok = false\n$1/' $N
broke note-units-as-bytes    $K 's/n \+= if c >= 0xF0u8 \{ 2u64 \}/n += if c >= 0xF0u8 { 1u64 }/' $N
broke note-own-answer-lost   $K 's/if plain \&\& change\.operation is \.Type \&\& change\.text == "\\n"/if false/' $N
broke note-app-edit-no-undo  $K 's/(    let done = s\.put\([^\n]*\n)/$1    if done { s.undo.truncate(s.undo.len() - 1u64) }\n/' $N
broke note-undo-by-letters   $K 's/    s\.typing = joins\n/    s.typing = false\n/' $N
broke note-selection-forgot  $K 's/        s\.sel = step\.before\n//' $N
broke note-draws-every-row   $J 's/        if row\.y > hi \{ break \}\n        if row\.y \+ row\.h < lo \{ continue \}\n//; s/        if y > hi \{ break \}\n//; s/if y \+ s\.at\[i\]\.h >= lo \&\& s\.more/if s.more/' $N
broke note-click-moves-caret $J 's/    \.Some\(field_change_at\(w, id, \.Select, "", f\.selection, f\.text_rev\)\)/    w.eph.caret = .Some(ui.engine.Caret { field: id, at: 0u32 })\n    .None/' $N
broke note-tag-of-a-piece    $K 's/    for k in s\.more\[i\]\.looks \{ if k\.what is \.Tap \{ tag: x \}[^\n]*\n//' $N
broke note-column-forgotten  $J 's/goal\.at == at \{ goal\.x \} else/goal.at != at { goal.x } else/' $N
broke note-ime-counts-all    $J 's/(rich_count_units\(b\[)s\.ime(\.\.std\.num\.min<u64>\(lo, end\)\]\))/${1}0u64$2/' $N
broke note-composed-is-saved $J 's/s\.compose\(w\.eph\.preedit_text\(\), from, to\)/{ s.text.push_bytes(w.eph.preedit_text()) }/' $N
broke note-picture-too-wide  $Q 's/std\.f32\.min\(r\.most_w, width - r\.less\)/r.most_w/' $N
broke note-room-without-one  $Q 's/    if r\.image\.is_none\(\) \|\| /    if /' $N
broke note-tick-not-drawn    pkg/ui/gpu/encode.blood 's/ \{ mi = emit_rich_marks_at\([^\n]*\n/ { mi += 1u64 }\n/' $N
broke note-text-unwiped      $K 's/(        let rev = s\.rev\n)        std\.crypto\.Wipe\.wipe_in_place\(mut s\.text\)\n        std\.crypto\.wipe_spare\(mut s\.text\)\n/$1/' $R
broke note-undo-unwiped      $K 's/        rich_forget_steps\(mut s\.undo\)\n//' $R
broke note-units-unwiped     $K 's/    rich_wipe_units\(mut units\)\n//' $R
broke note-grows-unwiped     $K 's/std\.crypto\.reserve_wiping\(mut s\.text, /s.text.reserve(/' $R
broke note-copy-grows        $K 's/std\.text\.with_capacity\(b\.len \+ 1u64\)/""/' $R
broke note-told-too-little   $K 's/    s\.told_z = std\.num\.min<u64>\(s\.told_z, used - hi\)\n//' $N
broke note-told-all-again    $K 's/    s\.told_z = if more \{ z \} else \{ n \}/    s.told_z = 0u64/' $N
broke note-told-elsewhere    $K 's/std\.f32\.to_bits\(s\.ox \+ x \* s\.zoom\)/std.f32.to_bits(x * s.zoom)/g' $N
broke note-told-half-a-line  pkg/ui/ui_text_area.h 's/\? 2u : 1u;\n    if \(b\[p\] == 0xC2u/? 1u : 1u;\n    if (b[p] == 0xC2u/' $N
# What the Mac is told of it, run by linux.sh ax.
area() { # name, file, perl expression
    [ -z "$names" ] || case " $names " in *" $1 "*) ;; *) case "$names" in "${1%%-*}-all") ;; *) return 0 ;; esac ;; esac
    git checkout -q -- .
    perl -0pi -e "$3" "$2"
    git diff --quiet && { echo "FAIL $1: the line to break was not found"; bad=1; return 0; }
    if BLOOD_SRC=$work "$here/linux.sh" ax > log 2>&1; then echo "FAIL $1: not noticed"; bad=1
    elif grep -q '^FAIL ax_area' log; then echo "PASS $1: $(grep -m1 -oE '^ax_area.m:[0-9]+' log)"
    else echo "FAIL $1: it does not compile"; head -3 log; bad=1; fi
}
freed() { # name, file, perl expression: like `area`, with the look at every freed block
    [ -z "$names" ] || case " $names " in *" $1 "*) ;; *) case "$names" in "${1%%-*}-all") ;; *) return 0 ;; esac ;; esac
    git checkout -q -- .
    perl -0pi -e "$3" "$2"
    git diff --quiet && { echo "FAIL $1: the line to break was not found"; bad=1; return 0; }
    if FREED_OF=freed_tests BLOOD_SRC=$work "$here/linux.sh" freed > log 2>&1; then echo "FAIL $1: not noticed"; bad=1
    elif grep -q 'UTF-' log; then echo "PASS $1: $(grep -m1 -A1 'UTF-' log | tail -1)"
    else echo "FAIL $1: it does not compile"; head -3 log; bad=1; fi
}
freed freed-change       pkg/ui/view.blood 's/if old is \.Some\(r\) \{ std\.text\.zeroize\(mut r\.change\.text\) \}/let _ = old/'
freed freed-pending      pkg/ui/step.blood 's/                    std\.text\.zeroize\(mut pending\.change\.text\)\n//g'
freed freed-measured     pkg/ui/rich_rows.blood 's/    std\.crypto\.Wipe\.wipe_in_place\(mut text\)\n\}/}/'
freed freed-given        pkg/ui/rich.blood 's/let came: \[u8\] = change\.text/let copy = std.bytes.of_str(change.text)\n                        let came: [u8] = copy/'
freed freed-composed     pkg/ui/slab/field.blood 's/        let raw: \[u8\] = text\n        return w\.eph/        let copy = std.bytes.of_str(text)\n        let raw: [u8] = copy\n        return w.eph/'
freed freed-applied      pkg/ui/rich.blood 's/    std\.text\.zeroize\(mut change\.text\)\n//'
freed freed-kept         pkg/ui/view.blood 's/    wipe_field_request\(std\.mem\.replace\(mut saved_request, \.None\)\)\n//'
freed freed-later        pkg/ui/step.blood 's/fn wipe_input\(move ev: Option<ui\.Input>\) \{/fn wipe_input(move ev: Option<ui.Input>) { drop_it(move ev) }\npriv fn drop_it(move _e: Option<ui.Input>) {}\nfn wipe_unused(move ev: Option<ui.Input>) {/'
freed freed-own-letters  pkg/ui/view.blood 's/if old is \.Some\(r\) \{ wipe_input_kind\(mut r\.event\.kind\) \}/let _ = old/'
V=pkg/ui/mac/a11y_mac.m
area note-area-stays          $V 's/            if \(removed\[i\] != 0uLL\) \[st dropArea:removed\[i\]\];\n//'
area note-area-of-a-secret    $V 's/    if \(el\.roleRaw != UI_A11Y_ROLE_TEXT_FIELD\) return NO;\n//'
area note-area-turned         $V 's/            if \(was_field && n->role != UI_A11Y_ROLE_TEXT_FIELD\)[^\n]*\n//'
area note-area-piece-is-all   $V 's/if \(ui_text_u32\(msg \+ 12\) != UI_TEXT_AREA_ALL \|\| /if (/'
area note-area-not-dropped    $V 's/\{ \[self dropArea:nodeId\]; return YES; \}/return YES;/'
area note-area-not-forgotten  $V 's/\[store_of\(a\) dropArea:0uLL\];//'
broke copy-of-dots            $F 's/if !f\.by_word \|\| ms == 0u64/if ms == 0u64/' $T
broke copy-unasked            $F 's/ \|\| ms == 0u64 \|\| sel/ || sel/' $T
broke copy-as-plain           $F 's/        w\.secret_out = \.Some\(part\)\n/        w.secret_out = .Some(part)\n        w.clipboard_dirty = true\n/' $T
broke copy-counts-dots        $F 's/t\.bytes_at\(sel\.start\(\) \/ ui\.SECRET_DOT_LEN, /t.bytes_at(sel.start(), /' $T
broke copy-read-typed         $F 's/    if f\.held \{ return CommitPrep [^\n]*\n//; s/    if current_field\(w, field\) is \.Some\(f\) && f\.held \{ return \.None \}\n//' $T
broke copy-read-edited        pkg/ui/step.blood 's/    if f\.held \{\n/    if false {\n/' $T
broke copy-read-caret         $F 's/    if f\.held \{ return \}\n//' $T
broke copy-read-span          $F 's/is \.Some\(f\) && f\.held \{\n        return \.Some\(\(if/is .Some(f) \&\& false {\n        return .Some((if/' $T
broke copy-read-unasked       pkg/ui/view.blood 's/read_only && t\.copy_ms\(\) > 0u64/read_only/' $T
broke copy-read-wide          pkg/ui/view.blood 's/if spec\.hug && set == 1u64/if spec.hug/' $T
broke copy-cut-uncopied       $F 's/return if gate is \.Wrote \{ (field_change\(mut w, field, ui\.FieldOperation\.Backspace, ""\)) \} else \{ \.None \}/return $1/' $T
broke copy-cut-as-if          $F 's/if w\.secret_copy is \.Refused \{ \.Rejected \} else \{ \.Wrote \}/.Wrote/' $T
O=pkg/ui/window/areas.blood H=pkg/ui/rich_a11y_tests.blood
broke note-away-sent-anyway   $O 's/if a\.text\.is_live\(\) && sh\.has_area_node\(a\.id\.bits\) \{/if a.text.is_live() {/' $H
broke note-away-left          $O 's/    let _ = TextAreaHost\.tell\(sh\.core\.host_handle\(\), msg\)\n//' $H
broke note-away-known         $O 's/if fresh \|\| s\.told_to != to \{/if fresh \&\& s.told_to != to {/; s/    t\.text\.tell\(\|mut s: RichBook\| \{ s\.told = false \}\)\n//' $H
broke note-away-lost          $O 's/if gone == id \{ sh\.area_told\[i\]\.lost = true \}//' $H
broke note-away-other-text    $O 's/a\.id\.bits == id && a\.text == text/a.id.bits == id/' $H
broke note-away-closed        $O 's/ && text\.is_live\(\) && sh\.has/ \&\& sh.has/' $H
broke note-away-tree-refused  $O 's/ \|\| sh\.a11y_dirty \{ return \}/ { return }/' $H
broke note-away-two-copies    $O 's/if fresh \|\| s\.told_to != to/if fresh/' $H
broke note-away-every-frame   $O 's/if \(whole \|\| !changed\) && std\.bytes\.eq\(next, msg\) \{ break \}//' $H
broke note-away-order         pkg/ui/window/shell.blood 's/(        if sh\.a11y_dirty \{ let _ = sh\.flush_a11y\(\) \}\n)(        provide \{ LiveTextAreaHost \} \{ sh\.sync_areas\(\) \}\n)/$2$1/' $H
area note-area-unwiped        pkg/ui/ui_text_area.h 's/            ui_text_wipe\(a->bytes, a->cap\);\n//'
area note-area-left-unwiped   pkg/ui/ui_text_area.h 's/    ui_text_wipe\(a->bytes, a->cap\);\n    free/    free/'
area note-area-scale          $V 's/    double sc = \[self pointScale\];\n    NSView \*view = self\.hostView;\n    if \(!view \|\| !view\.window\) return NSMakePoint/    double sc = 1.0;\n    NSView *view = self.hostView;\n    if (!view || !view.window) return NSMakePoint/'
area note-area-offered-to-all $V 's/return \[self area\] != NULL;/return YES;/'
# The Linux host's text caches, run by linux.sh words.
words() { # name, file, perl expression
    [ -z "$names" ] || case " $names " in *" $1 "*) ;; *) return 0 ;; esac
    git checkout -q -- .
    perl -0pi -e "$3" "$2"
    git diff --quiet && { echo "FAIL $1: the line to break was not found"; bad=1; return 0; }
    # Its buffer may also have grown in place.
    if again env BLOOD_SRC="$work" "$here/linux.sh" words && again env BLOOD_SRC="$work" "$here/linux.sh" words && again env BLOOD_SRC="$work" "$here/linux.sh" words; then echo "FAIL $1: not noticed"; bad=1
    elif grep -q '^FAIL forget: drawn 1' log; then echo "PASS $1: $(grep -m1 -oE 'after [0-9]+, closed [0-9]+' log)"
    else echo "FAIL $1: it does not compile"; head -3 log; bad=1; fi
}
X=pkg/ui/linux/text_linux.c G=pkg/ui/linux/wgpu_linux.c
words shaped-runs-stay      $X 's/(    )forget_shapes\(t\);\n(    ui_linux_wipe\(t->shaped)/$2/'
words runs-freed-unwiped    $X 's/    ui_linux_wipe\(e->buf,[^\n]*\n//'
words glyphs-stay           $X 's/    ui_linux_wipe\(t->shaped, \(size_t\)t->shaped_cap \* sizeof\(Shaped\)\);\n    if/    if/'
words shaping-stays         $X 's/    if \(t->buf\) wipe_shaping\(t->buf, t->buf_room\);\n//'
words shaping-grows         $X 's/if \(hb_buffer_pre_allocate\(t->buf, len\)\) //'
words widths-stay           $G 's/    ui_linux_wipe\(g_measure\.widths, sizeof\(g_measure\.widths\)\);\n//'
words measuring-stays       $G 's/    if \(g_measure\.buf\) ui_measure_wipe_shaping_locked\(\);\n//'
words measuring-grows       $G 's/if \(hb_buffer_pre_allocate\([^\n]*\)\) (g_measure\.buf_room = \(unsigned int\)text_len;)/$1/'
# The Mac shell's event pump, run by linux.sh keys.
keys() { # name, file, perl expression
    [ -z "$names" ] || case " $names " in *" $1 "*) ;; *) return 0 ;; esac
    git checkout -q -- .
    perl -0pi -e "$3" "$2"
    git diff --quiet && { echo "FAIL $1: the line to break was not found"; bad=1; return 0; }
    if BLOOD_SRC=$work "$here/linux.sh" keys > log 2>&1; then echo "FAIL $1: not noticed"; bad=1
    elif grep -q 'keys: .* [1-9][0-9]* wrong' log; then echo "PASS $1: $(grep -m1 -oE '^keys.m:[0-9]+' log)"
    else echo "FAIL $1: it does not compile"; head -3 log; bad=1; fi
}
P=pkg/ui/mac/shell_mac.m H=pkg/ui/ui_key_hold.h
Y=pkg/ui/mac/secret_mac.h
keys key-code-alone       $P 's/if \(mac_secure_key_has_text\(e, named\) && /if (false \&\& /'
keys text-always-wins     $Y 's/    bool own = [^\n]*/    bool own = true;/'
keys old-accent-stays     $P 's/ *g_secure_dead = 0u;
//'
keys only-the-first-part  $P 's/for \(NSUInteger at = 0u; mac_secure_own_text\(e, &at, typed, &typed_len\);\) \{/for (NSUInteger at = 0u; at == 0u \&\& mac_secure_own_text(e, \&at, typed, \&typed_len);) {/'
keys half-forgotten       $Y 's/\{ g_secure_half = \(UniChar\)c; continue; \}/{ continue; }/'
keys private-is-no-text   $Y 's/\(c\) <= 0xF747u\)/(c) <= 0xF8FFu)/'
keys function-key-typed   $Y 's/ \|\| MAC_IS_FUNCTION_KEY\(c\)\) continue;/) continue;/'
keys half-waits-for-keys  $Y 's/    g_secure_half = 0u;
    size_t n = mac_units_utf8/    size_t n = mac_units_utf8/'
keys half-goes-elsewhere  $Y 's/g_secure_dead = 0u; g_secure_half = 0u; \}/g_secure_dead = 0u; }/'
keys stack-left           $P 's/ *mac_secure_wipe_stack\(\);
//'
keys return-is-no-key     $Y 's/return c == 13u [^\n]*/return 0;/'
keys named-keys-win       $Y 's/    if \(named != 0 && named != . .\) return [^\n]*/    if (named != 0) return false;/'
keys nothing-waits        $P 's/    if \(event_moves_focus\(ev\.kind\)\) ui_key_hold_begin[^\n]*\n//'
keys keys-do-not-wait     $P 's/ case UI_INBOX_EV_KEY: case UI_INBOX_EV_TEXT:/ case 99u:/'
keys typed-text-no-wait   $P 's/ case UI_EV_COMMIT: case UI_EV_SELECT:/ case UI_EV_SELECT:/'
keys click-does-not-wait  $P 's/case UI_INBOX_EV_DOWN: //'
keys release-no-wait      $P 's/ case UI_INBOX_EV_UP: case UI_INBOX_EV_KEY/ case UI_INBOX_EV_KEY/'
keys command-no-wait      $P 's/ case UI_EV_SYSTEM: case UI_EV_DROP/ case UI_EV_DROP/'
keys moves-overtake       $P 's/\(button_waits \? motion : 0\)/0/'
keys motion-always-waits  $P 's/\(button_waits \? motion : 0\)/motion/'
keys wait-ends-too-early  $H 's/ && empty\)/ \&\& (empty || 1))/'
keys frees-another-window $P 's/bool on = [^\n]*/bool on = false;/'
keys moving-is-ignored    $P 's/key_hold\.moving = next\.pad != 0u/key_hold.moving = false/'
keys waits-for-ever       $H 's/(moving\) && h->polls <) UI_KEY_HOLD_POLLS\);/$1 ~0u);/'
keys oversleeps           $P 's/ && wait_ms > 4uLL\) wait_ms = 4uLL;/ \&\& 0) wait_ms = 4uLL;/'
keys sleeps-on-a-key      $P 's/(match_key_due, NULL\)\)) has_pending = true;/$1 (void)0;/'
keys blind-to-the-method  $P 's/ \|\| ui_key_hold_blind\(&s->key_hold\)//'
keys blind-takes-all      $H 's/h->had_one \|\| //'
[ $bad = 0 ] && echo "all noticed" || exit 1
