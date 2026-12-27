#!/bin/bash
# Deliberately broken copies of the accessibility and input method work: each must be caught.
#   broken.sh <checkout of vultisig/blood at vulti/ui-a11y> <scratch folder> [objc|blood]
# `blood` must be in the PATH for the second kind. The checkout is copied, not changed.
set -u
src=$(cd "$1" && pwd); mkdir -p "$2"; tmp=$(cd "$2" && pwd); kind=${3:-all}; here=$(cd "$(dirname "$0")" && pwd)
caught=0; missed=0
# Blood keeps some 90 MB for every folder it has built in, and never drops it: keep that in here.
export BLOOD_CACHE_DIR=$tmp/cache; trap 'rm -rf "$tmp/cache"' EXIT
fresh() { rm -rf "${tmp:?}/copy"; git -C "$src" worktree prune; git -C "$src" worktree add -q --detach "$tmp/copy" HEAD || exit 1; }
# try <what is broken> <file> <python: old text> <new text> <command that must fail>
try() {
    git -C "$tmp/copy" checkout -q -- . || exit 1
    OLD=$3 NEW=$4 python3 - "$tmp/copy/$2" <<'P' || { echo "NOT APPLIED: $1"; missed=$((missed + 1)); return; }
import os, sys
p = sys.argv[1]; s = open(p).read(); a = os.environ['OLD']
if s.count(a) != 1: sys.exit(1)
open(p, 'w').write(s.replace(a, os.environ['NEW']))
P
    if out=$(cd "$tmp/copy" && eval "$5" 2>&1); then echo "MISSED: $1"; missed=$((missed + 1))
    elif echo "$out" | grep -qE "$6"; then echo "caught: $1"; caught=$((caught + 1))
    else echo "BROKE THE BUILD, says nothing: $1"; echo "$out" | tail -5; missed=$((missed + 1)); fi
}
fresh
if [ "$kind" != blood ]; then
    m=pkg/ui/mac/a11y_mac.m h=pkg/ui/mac/a11y_map.h run="$here/build.sh . $tmp/objc" hit='[1-9][0-9]* wrong|^rows.m|^index out of range'
    try "a row that goes keeps its old name" $m '    el.labelText = @"";
    el.valueText = @"";' '' "$run" "$hit"
    try "a built row gets a new object" $m '[st takeStandInFor:n] ?: ' '' "$run" "$hit"
    try "a secure field keeps a value sent by mistake" $m 'n->role == UI_A11Y_ROLE_SECURE_FIELD ? @""
                : ' '' "sed -i 's/if (role == UI_A11Y_ROLE_SECURE_FIELD) return UI_AX_VALUE_NONE;//' $h; $run" "$hit"
    try "a secure field tells its length" $m '    if (self.roleRaw == UI_A11Y_ROLE_SECURE_FIELD) return 0;
' '' "sed -i 's/n->role == UI_A11Y_ROLE_SECURE_FIELD ? @\"\"/0 ? @\"\"/' $m; $run" "$hit"
    try "every action is offered everywhere" $m 'if (selector == @selector(accessibilityPerformPress)) return [self takesActions] && ui_ax_can_press(self.roleRaw);' '' "$run" "$hit"
    try "an element asks AppKit for actions it does not have" $m 'NSMutableArray<NSAccessibilityActionName> *names = [NSMutableArray array];' 'NSMutableArray<NSAccessibilityActionName> *names = [super accessibilityActionNames];' "$run" "$hit|unrecognized selector"
    try "an action sent by name goes to AppKit" $m 'else if ([action isEqualToString:NSAccessibilityPressAction]) [self accessibilityPerformPress];' 'else if ([action isEqualToString:NSAccessibilityPressAction]) [super accessibilityPerformAction:action];' "$run" "$hit|unrecognized selector"
    try "an action sent by name is dropped" $m '    else if ([action isEqualToString:NSAccessibilityIncrementAction]) [self accessibilityPerformIncrement];
' '' "$run" "$hit"
    try "a disabled control offers its press" $m 'return self.nodeId != 0uLL && (self.flagsRaw & UI_A11Y_FLAG_DISABLED) == 0u;' 'return self.nodeId != 0uLL;' "$run" "$hit"
    try "a press is sent for a slider" $m 'if:ui_ax_can_press(self.roleRaw)]' 'if:YES]' "$run" "$hit"
    try "layout boxes count as parents" $m 'if ([p isAccessibilityElement]) return p;' 'return p;' "$run" "$hit"
    try "layout boxes stay in the tree" $h 'return ui_ax_role(n->role)[2] == '"'G'" 'return false && ui_ax_role(n->role)[2] == '"'G'" "$run" "$hit"
    try "stand-ins outlive their list" $m '    for (UiA11yElement *el in self.standIns.allValues) [el invalidateElement];
' '' "$run" "$hit"
    try "an unbuilt row is asked for by the wrong number" $h '((pos - 1u) << UI_A11Y_ACT_ROW_SHIFT)' '(pos << UI_A11Y_ACT_ROW_SHIFT)' "$run" "$hit"
    try "an unbuilt row lies one row off" $h '((float)pos - (float)built)' '((float)pos - (float)built + 1.0f)' "$run" "$hit"
    try "a control's own text is read twice" $h 'return owner_named && ui_ax_can_press(owner)' 'return false && owner_named && ui_ax_can_press(owner)' "$run" "$hit"
    try "a selected tab reads as off" $h 'n->role == UI_A11Y_ROLE_TAB ? UI_A11Y_FLAG_SELECTED : ' '' "$run" "$hit"
    try "a secret field's caret is told of" $m 'el.roleRaw != UI_A11Y_ROLE_TEXT_FIELD) return false;  // not' 'false) return false;  // not' "$run" "$hit"
    try "a secret field takes a caret" $m '    return self.roleRaw == UI_A11Y_ROLE_TEXT_FIELD && [self takesActions]' '    return (self.roleRaw == UI_A11Y_ROLE_TEXT_FIELD || self.roleRaw == UI_A11Y_ROLE_SECURE_FIELD) && [self takesActions]' "sed -i 's/ | UI_A11Y_FLAG_SECURE)) == 0u/)) == 0u/' $m; $run" "$hit"
    try "a field without the focus is not asked to take it" $m '    if (!self.isAccessibilityFocused) [st emitAction:UI_A11Y_ACT_FOCUS nodeId:self.nodeId];
' '' "$run" "$hit"
    try "a selection past the end is sent as it is" $h '    if (place > units) place = units;
' '' "sed -i 's/(range.length < left ? range.length : left)/range.length/' $m; $run" "$hit"
    try "a password promises that a selection can be set" $m 'Class c = [self takesSelection] ? [UiA11yPlainField class] : [UiA11yElement class];' 'Class c = [UiA11yPlainField class];' "$run" "$hit"
    try "a field that becomes a password's still promises it" $m 'if (object_getClass(self) != c) object_setClass' 'if (c == [UiA11yPlainField class]) object_setClass' "$run" "$hit"
    try "a plain field does not promise it" $m '            [el settle];
' '' "$run" "$hit"
    try "nobody is told that the focus is gone" $m 'if (did_focus_change) {' 'if (did_focus_change && next_focus_el) {' "$run" "$hit"
    s=pkg/ui/mac/shell_mac.m hit='input method: .* [1-9][0-9]* wrong'
    try "the input method learns where a secret's caret is" $s '    if (s->ime_cursor.active == UI_IME_SECURE) {
        *out' '    if (false) {
        *out' "$run" "$hit"
    try "the input method learns where a secret field lies" $s '    if (c.active == UI_IME_SECURE) c = (UiImeCursor){ 0 };
' '' "$run" "$hit"
    try "the input method reads the text of the field before a secret one" $s 'c->active == UI_IME_SECURE || (' '(' "$run" "$hit"
    try "an event says which character went into a secret field" $s '    if (shell_takes_secret(s)) {
        // Not a key' '    if (false) {
        // Not a key' "$run" "$hit"
    try "a secret field takes a composition" $s 'if (!s || shell_takes_secret(s)) return;' 'if (!s) return;' "$run" "$hit"
    try "a composition goes on into a secret field" $s '    if (next.active != 1u) {' '    if (next.active == 0u) {' "$run" "$hit"
    hit='composition by the pump: .* [1-9][0-9]* wrong'
    try "the keys of a burst come all at once" $s 'match_key_hold, NULL)) return NSEventMaskAny;' 'match_key_hold, NULL) || true) return NSEventMaskAny;' "$run" "$hit"
    try "a held key's repeats do not say so" $s 'dst->ime_key_repeat = (e.isARepeat == YES);' 'dst->ime_key_repeat = false;' "$run" "$hit"
    try "a focus still moving ends a composition" $s '    if (next.active != 1u) {' '    if (next.active != 1u || next.pad != 0u) {' "$run" "$hit"
fi
if [ "$kind" != objc ]; then
    export BLOOD_JOBS=${BLOOD_JOBS:-3}; hit='failed=[1-9]'
    # The focus that a sheet took, and a key that is held.
    back='blood test pkg/ui/focus_back_tests.blood'
    try "the app takes the focus away and it comes back" pkg/ui/step.blood '                w.forget_covered()
                if focus_button' '                if focus_button' "$back" "$hit"
    try "the host takes the focus away and it comes back" pkg/ui/step.blood '                clear_pending_focus(mut w)
                w.forget_covered()' '                clear_pending_focus(mut w)' "$back" "$hit"
    try "the rest of a password goes into a plain field" pkg/ui/routing/authority.blood '                && (w.eph.secret_focus.is_none() || w.is_secret_field(id))' '' "$back" "$hit"
    try "a field that goes is forgotten to be a password's" pkg/ui/routing/authority.blood '    eph.secret_focus = secret
' '' "$back" "$hit"
    try "a held Return presses again and again" pkg/ui/step.blood 'if w.key_repeats { w.key_handled = true; return (.Idle, .Done) }' '' "$back" "$hit"
    a=pkg/ui/a11y.blood r=pkg/ui/routing/reveal.blood
    reach="blood test pkg/ui/a11y_reach_tests.blood" ime="blood test pkg/ui/ime_compose_tests.blood" mac="blood test pkg/ui/mac_a11y_tests.blood"
    try "the tree carries a secure field's value" $a 'if is_secure { vat = 0u32; vlen = 0u32;' 'if is_secure {' "$reach" "$hit"
    try "a secure field can be called a plain one" $a 'if is_secure { .SecureField } else if field_label' 'if field_label' "$reach" "$hit"
    try "a combined box leaves its texts in the tree" $a 'if in_combined && !is_interactive' 'if false && in_combined && !is_interactive' "$reach" "$hit"
    try "a range is not clamped" $a 'if now < lo { lo } else if now > hi { hi } else { now }' 'now' "$reach" "$hit"
    try "an action answers for another" $r 'k.binding.owner != owner || k.binding.act != act' 'k.binding.owner != owner' "$reach" "$hit"
    try "a disabled control still acts" $r 'let .Some(target) = k.target else { continue }' 'let target = k.target ?? w.bindings[b].keys[0].target ?? return .None' "$reach" "$hit"
    try "Tab passes over what a scroll hides" $r '        return .Some(r.target)
    }
    .None' '        return .None
    }
    .None' "$reach" "$hit"
    try "Tab stops at a disabled control" $r 'if !r.enabled || r.target.window' 'if r.target.window' "$reach" "$hit"
    try "a box that is no stop is one" pkg/ui/step.blood '        if id != w.eph.focus && ui.engine.is_no_tab_stop(w.slab.v.decl, id) { continue }
' '' "$reach" "$hit"
    try "Tab stops at a secret that is only shown" pkg/ui/view.blood '    v.no_tab_stop()
}

fn secret_editor_declare' '}

fn secret_editor_declare' "$ime" "$hit"
    try "a secret's height tells its lines" $a 'if rows is .Some((row_h, vh)) { a11y_part_in_view(shown.clip[i], area, row_h, vh) } else { area }' 'area' "$ime" "$hit"
    try "a secret field's caret is told on" pkg/ui/window/core.blood 'was.active == 1u32 && now.active == 1u32 &&' '' "$ime" "$hit"
    try "a pressable row has no name" $a 'role is .Button | .ListItem | .Link' 'role is .Button | .Link' "$reach" "$hit"
    try "a declared text field stays without a role" $a '        8u32 => .Some(.TextField)
' '' "$reach" "$hit"
    f=pkg/ui/slab/field.blood res="blood test pkg/ui/secret_residue_tests.blood"
    try "a secret field's caret goes where a reader says" $f 'if f.id != id || f.secret is .Some(_) { return .None }' 'if f.id != id { return .None }' "sed -i '/^    if is_secure_node(if w.staged/d' $f; $reach" "$hit"
    try "so does that of a field marked secure" $f '    if is_secure_node(if w.staged { w.draft.decl } else { w.slab.v.decl }, f.node) { return .None }
' '' "$reach" "$hit"
    try "a reader's caret ends a composition" $f '    if w.eph.preedit is .Some(p) && p.field == id { return .None }
    let was' '    let was' "$reach" "$hit"
    try "a reader's place counts in the input method's part" $f 's.snap(s.byte_of(unit.to_u64()))' 's.snap(s.ime + unit.to_u64())' "$reach" "$hit"
    try "a selection's end moves its start too" $f 'anchor: if extend { was.anchor } else { to }, caret: to })' 'anchor: to, caret: to })' "$reach" "$hit"
    try "a jump far away in a note is not told" pkg/ui/window/core.blood '(other_part || was.sel_start' '(was.sel_start' "$ime" "$hit"
    try "a new note leaves a copy of its text" pkg/ui/rich.blood 'let bytes: [u8] = text' 'let bytes = std.bytes.of_str(text)' "$res" "$hit"
    try "a message to the host is freed with its words" pkg/ui/window/areas.blood '    std.crypto.Wipe.wipe_in_place(mut next)
' '' "$res" "$hit"
    try "what is typed or pasted is freed unwiped" pkg/ui/step.blood '                    std.text.zeroize(mut pending.change.text)
                    if begun {
                        d.phase = .AfterEditDraw' '                    if begun {
                        d.phase = .AfterEditDraw' "$res" "$hit"
    try "a chosen part of several reads as off" pkg/ui/mac/a11y_map.h '    if (n->role == UI_A11Y_ROLE_RADIO_BUTTON) on = UI_A11Y_FLAG_SELECTED | UI_A11Y_FLAG_CHECKED;
' '' "$mac" "$hit"
    try "the parts of a segmented control are plain buttons" pkg/ui/kit/controls.blood '    v.describe_role(.RadioButton)
}

@inline
fn segments_shell' '}

@inline
fn segments_shell' "$mac" "$hit"
    try "a list scrolls one row short" $r 'l.scroll_to(end.saturating_sub(l.view))' 'l.scroll_to(top.saturating_sub(l.view))' "$reach" "$hit"
    try "no room for the focus ring" $r 'REVEAL_MARGIN: f32 = 4.0' 'REVEAL_MARGIN: f32 = 0.0' "$reach" "$hit"
    try "the kit's slider ignores a screen reader" pkg/ui/step.blood 'if slot is .None && act == ui.ACT_INCREMENT { slot = ui.owned_slot(w, id, 0u16, .Some(.Up)) }' '' "$reach" "$hit"
    try "an emoji counts as one unit" pkg/ui/text/edit_core.blood 'seen += if cp >= 0x10000u32 { 2u64 } else { 1u64 }' 'seen += 1u64' "$ime" "$hit"
    try "the range to replace is dropped" pkg/ui/window/core.blood 'if ev.a < 0 || ev.b < 0 { return .None }' 'if ev.a < 1000000 { return .None }' "$ime" "$hit"
    try "a composition replaces the text before it" pkg/ui/ui_ime.h '|| preedit_len > 0u' '' "$ime" "$hit"
    try "the input method is told a secure field's text" pkg/ui/slab/field.blood 'if mk.node == node && mk.extra == MARK_SECURE { return true }' 'if mk.node == node && mk.extra == MARK_SECURE { return false }' "$ime" "$hit"
    try "what lies under a composition is told too" pkg/ui/ui_ime.h 'field > sel_start && field <= sel_end' 'false && field <= sel_end' "$ime" "$hit"
    try "an identifier is lost on the way" $a '                    tag = (mk.value_at, mk.value_len)' '' "$reach" "$hit"
    try "the kit's disabled button is plain text" pkg/ui/kit/button.blood '            v.describe_role(.Button)
' '' "$mac" "$hit"
fi
git -C "$src" worktree remove --force "$tmp/copy"
echo "$caught caught, $missed not"
[ $missed = 0 ]
