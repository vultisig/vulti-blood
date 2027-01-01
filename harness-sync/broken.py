#!/usr/bin/env python3
"""Shows the harness can fail: builds copies of blood/sync with one deliberate
fault each, outside the repo, and runs the test that should catch it.

    python3 -I harness-sync/broken.py <scratch folder> [name...]

Runs the tests at 5% of their counts (VY_PERCENT), four copies at a time
(VY_JOBS). The tests are linked with each copy's library, so nothing of one
copy is in another. Prints a table; a copy nobody catches is said so, and the
exit status is then 1."""
import glob
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
# name: file, what is there, what is put there, the test
FAULTS = {
    # v_entry.blood: a copy whose short secret texts lie in it, so that a move leaves them behind
    'password-cloned': ('v_entry.blood', '        password: own(e.password),\n', '        password: e.password.clone(),\n', 'short_texts'),
    'code-cloned': ('v_entry.blood', '        secret: own(t.secret),', '        secret: t.secret.clone(),', 'short_texts'),
    # log.blood, packed.blood, sketch.blood
    'search-stops-short': ('log.blood', '!= .Greater { base = base + half }', '== .Less { base = base + half }', 'applying'),
    'batch-count-little-endian': ('log.blood', '    m.push_u32_be(ids.len().to_u32())\n', '    m.push_u32_le(ids.len().to_u32())\n', 'applying'),
    'ecdsa-not-checked': ('log.blood', '.verify(key, message.view_of(), sig)? } catch { _ => false }) {', '.verify(key, message.view_of(), sig)? || true } catch { _ => false }) {', 'applying'),
    'mldsa-not-checked': ('log.blood', '    try { k.verify_in(sync.vault.vault3.RETIRE_CONTEXT, message.view_of(), pq)? } catch { _ => { fail .BadRetirement } }\n', '', 'applying'),
    'bad-der-a-bad-retirement': ('log.blood', 'sig_of_der(der, mut sig)? } catch { _ => { fail MALFORMED } }', 'sig_of_der(der, mut sig)? } catch { _ => { fail .BadRetirement } }', 'applying'),
    'batch-id-not-checked': ('log.blood', '                if batch_id(m) != b { fail .BadRetirement }\n', '', 'applying'),
    'batches-always-written': ('log.blood', '    if !m.is_empty() {\n        out.push_str(",\\"batches\\":")', '    if true {\n        out.push_str(",\\"batches\\":")', 'json_read_and_written'),
    'null-batches-taken': ('log.blood', '    if !n.is_map() { return .None }\n    let it = n.members()\n', '    if n.is_null() { return .Some(out) }\n    if !n.is_map() { return .None }\n    let it = n.members()\n', 'json_read_and_written'),
    # held.blood
    'held-capitals-lost': ('held.blood', '    let letter = v + std.simd.u8x16.splat(159)\n', '    let letter = (v | std.simd.u8x16.splat(32)) + std.simd.u8x16.splat(159)\n', 'hex_and_what_is_none'),
    'held-sixteen-not-looked-at': ('held.blood', '| low, x | y)', '| low, x)', 'hex_and_what_is_none'),
    'held-last-not-looked-at': ('held.blood', '        let (b, e) = sixteen(text, n - 32)\n        bad = bad | e\n', '        let (b, _) = sixteen(text, n - 32)\n', 'hex_and_what_is_none'),
    'held-short-not-looked-at': ('held.blood', '        return bad < 16\n', '        return true\n', 'hex_and_what_is_none'),
    'held-half-a-byte-lost': ('held.blood', 'if half == 0 || text.len() % 2 != 0 { return .None }', 'if half == 0 { return .None }', 'hex_and_what_is_none'),
    'held-ten-and-more': ('held.blood', 'sat_sub(digit, std.simd.u8x16.splat(9))', 'sat_sub(digit, std.simd.u8x16.splat(10))', 'hex_and_what_is_none'),
    'held-number-taken': ('log.blood', 'if m.value.is_str() { Held.of_digits(', 'if raw.len() > 1 { Held.of_digits(', 'hex_and_what_is_none'),
    'held-last-digits': ('held.blood', '    for i in 4 * n..b.len() {', '    for i in 4 * n..0 {', 'json_read_and_written'),
    'split-by-record-only': ('log.blood', '    if !one_batch(retired) { retired.sort_by { a, b => std.text.cmp(a.value, b.value) } }\n', '', 'split'),
    'split-big-counts': ('log.blood', 'let big = if FRAME + takes > max { takes } else { 0 }', 'let big: u64 = 0', 'split'),
    'split-one-byte-more': ('log.blood', '- at.big > max && at.size > FRAME', '- at.big > max + 1 && at.size > FRAME', 'split'),
    'split-frame': ('log.blood', 'const FRAME: u64 = 64', 'const FRAME: u64 = 65', 'split'),
    'added-though-retired': ('log.blood', '    if log.retired.contains(id) { return false }\n', '', 'mending'),
    'delta-sends-retired': ('log.blood', 'records.meets(theirs.records, id) || retired.meets(theirs.retired, id) }', 'records.meets(theirs.records, id) }', 'summaries_and_sketches'),
    'delta-all-batches': ('log.blood', 'if named.all.contains(b) { d.batches.insert', 'if true { d.batches.insert', 'summaries_and_sketches'),
    'apply-changes-first': ('log.blood', '    if bad is .Some(e) { fail e }\n    let blobs', '    delta.batches.for_each { b, batch => log.batches.insert(b.clone(), batch.clone()) }\n    if bad is .Some(e) { fail e }\n    let blobs', 'applying'),
    'apply-huge-wins': ('log.blood', 'if theirs > BATCH_IDS && mine <= BATCH_IDS {', 'if false {', 'applying'),
    'apply-huge-from-1024': ('log.blood', 'if theirs > BATCH_IDS && mine', 'if theirs >= BATCH_IDS && mine', 'applying'),
    'apply-tie-other-way': ('log.blood', 'std.text.cmp(now, b) == .Less)', 'std.text.cmp(now, b) == .Greater)', 'applying'),
    'apply-takes-their-batch': ('log.blood', '        if !held { log.retired.insert(id.clone(), r.value.clone()) }', '        log.retired.insert(id.clone(), r.value.clone())', 'applying'),
    'apply-counts-known': ('log.blood', '        if log.records.contains(id) || log.retired.contains(id) { continue }', '        if log.retired.contains(id) { continue }', 'applying'),
    'apply-keeps-unnamed': ('log.blood', '    if !delta.batches.is_empty() { log.drop_unnamed_batches() }\n', '', 'applying'),
    'apply-drops-always': ('log.blood', '    if !delta.batches.is_empty() { log.drop_unnamed_batches() }\n', '    log.drop_unnamed_batches()\n', 'applying'),
    'mend-every-time': ('log.blood', '    if log.mended { return }\n', '', 'mending'),
    'mend-not-refiled': ('log.blood', '            if blob.sealed() is .Some(b) { let _ = log.add(b) }\n', '', 'mending'),
    'mend-keeps-records': ('log.blood', '    for id in proven { let _ = log.records.remove(id) }\n', '', 'mending'),
    'mend-id-not-checked': ('log.blood', 'let holds = batch_id(m) == b && ', 'let holds = ', 'mending'),
    'mend-list-not-checked': ('log.blood', '                if lists(batch.ids, id) {', '                if true {', 'mending'),
    'pack-takes-capitals': ('packed.blood', '    for i in 0..6u64 { t[97 + i] = (10 + i).to_u8() }', '    for i in 0..6u64 { t[97 + i] = (10 + i).to_u8(); t[65 + i] = (10 + i).to_u8() }', 'packed'),
    'pack-no-prefix-needed': ('packed.blood', '.Some(b) => put_id(mut out, b), .None => false }', '.Some(b) => put_id(mut out, b), .None => put_id(mut out, r.value) }', 'packed'),
    'unpack-more-after': ('packed.blood', 'if p.is_at_end() { .Some(d) }', 'if true { .Some(d) }', 'packed'),
    'settle-keeps-first': ('log.blood', '{ list.truncate(list.len() - 1) }\n        list.push(r)', '{ continue }\n        list.push(r)', 'twice_and_out_of_order'),
    'settle-not-sorted': ('packed.blood', '    s.records.settle()\n', '', 'twice_and_out_of_order'),
    'walk-stands-still': ('log.blood', '            .Less => { w.at = w.at + 1 },', '            .Less => { return false },', 'summaries_and_sketches'),
    'sketch-tag': ('sketch.blood', "const GONE: u8 = 't'", "const GONE: u8 = 'r'", 'summaries_and_sketches'),
    'sketch-padding-taken': ('sketch.blood', '    if at % 8 != 0 && data[at / 8].to_u64()', '    if false && data[at / 8].to_u64()', 'summaries_and_sketches'),
    'sketch-out-of-range': ('sketch.blood', '        if h >= range { return .None }\n', '', 'summaries_and_sketches'),
    'sketch-equal-dropped': ('sketch.blood', '    hashes.sort()\n', '    hashes.sort()\n    hashes.dedup()\n', 'summaries_and_sketches'),
    'fingerprint-without-tags': ('sketch.blood', 'hash_item(mut h, mut b, GONE, id)', 'hash_item(mut h, mut b, HELD, id)', 'summaries_and_sketches'),
    # rules.blood
    'edit-notes-and-line': ('rules.blood', 'names(e, "note_line") && !notes', 'names(e, "note_line")', 'rules'),
    'edit-piece-a-code': ('rules.blood', 'names(e, "totp") && has_whole_code(e)', 'names(e, "totp") && e.totp.is_some()', 'rules'),
    'edit-old-form-clears-notes': ('rules.blood', 'notes: !(label || factor)', 'notes: true', 'rules'),
    'note-edit-of-any-item': ('rules.blood', '    if i.kind != NOTE { return .None }\n', '', 'rules'),
    'edit-by-its-new-name': ('rules.blood', 'match e.edit_of { .Some(u) => u.clone(), .None => e.username.clone() }', 'e.username.clone()', 'rules'),
    'released-site-as-written': ('rules.blood', '    if sync.vault.sites.site_of_login(edit.host)? == site { .Some(site) } else { .None }', '    .None', 'rules'),
    'login-id-without-zero': ('rules.blood', '    h.update(zero)\n', '', 'rules'),
    'a-file-by-its-login': ('rules.blood', 'if e.item.is_some() || e.file.is_some() || note_edit', 'if e.item.is_some() || note_edit', 'rules'),
    'page-host-not-normalised': ('login_page.blood', '    if sync.vault.sites.ends_in_number(host) {', '    if false {', 'rules'),
    'later-by-none': ('rules.blood', 'std.num.max(now, std.u64.saturating_add(than, 1))', 'std.num.max(now, than)', 'reconcile_and_resolve'),
    'marker-keeps-file': ('rules.blood', 'label: "", name: "", mime: "", size: 0, blob: f.blob.clone()', 'label: "", name: f.name.clone(), mime: "", size: 0, blob: f.blob.clone()', 'reconcile_and_resolve'),
    'passkey-has-a-login': ('rules.blood', 'fn login_key(e: sync.vault.entry.Entry) -> Option<Login> needs { sync.vault.sites.Psl } {\n    if e.passkey.is_some() { return .None }\n', 'fn login_key(e: sync.vault.entry.Entry) -> Option<Login> needs { sync.vault.sites.Psl } {\n', 'reconcile_and_resolve'),
    'locked-delete-taken': ('rules.blood', '    if e.deleted { return false }\n', '', 'reconcile_and_resolve'),
    'locked-item-edit-taken': ('rules.blood', '(e.edit_of.is_none() || item.kind == NOTE) && ', '', 'reconcile_and_resolve'),
    'locked-passkey-edit-taken': ('rules.blood', 'return e.password.is_empty() && e.edit_of.is_none() }', 'return e.password.is_empty() }', 'reconcile_and_resolve'),
    'accepted-keeps-page': ('rules.blood', 'e.login_url = sync.login_page.of_proposal(proposal.login_url, proposal.host)', 'e.login_url = proposal.login_url.clone()', 'reconcile_and_resolve'),
    'accepted-keeps-sites': ('rules.blood', '    e.alt_hosts.clear()\n', '', 'reconcile_and_resolve'),
    'accepted-label-as-sent': ('rules.blood', '    e.label = sync.vault.clean_label(proposal.label) ?? ""\n', '', 'reconcile_and_resolve'),
    'accepted-keeps-piece': ('rules.blood', '    if !has_whole_code(e) { e.wipe_totp() }\n', '', 'reconcile_and_resolve'),
    'together-newest-only': ('rules.blood', '        one.password_history.push(sync.vault.entry.PastPassword { password: sync.vault.text.own(e.password)', '        if false { continue } else { continue }\n        one.password_history.push(sync.vault.entry.PastPassword { password: sync.vault.text.own(e.password)', 'reconcile_and_resolve'),
    'together-history-not-capped-by-now': ('rules.blood', 'replaced_at: std.num.min(e.updated_at, now) })', 'replaced_at: e.updated_at })', 'reconcile_and_resolve'),
    'together-old-name': ('rules.blood', '    if last_that(saves, { _, _, c => c.username }) is .Some(k) {', '    if false { let k: u64 = 0;', 'reconcile_and_resolve'),
    'together-line-twice': ('rules.blood', '.note_line && !has_line(one.notes, line) {', '.note_line {', 'reconcile_and_resolve'),
    'together-edit-carries-code': ('rules.blood', 'has_whole_code(e) && (add || c.totp)', 'has_whole_code(e)', 'reconcile_and_resolve'),
    'together-factor-of-any': ('rules.blood', 'e.second_factor.is_some() && (add || c.second_factor)', 'e.second_factor.is_some()', 'reconcile_and_resolve'),
    'together-page-of-newest': ('rules.blood', '    while one.login_url.is_none() && i > 0 {', '    while false && i > 0 {', 'reconcile_and_resolve'),
    'stays-by-date-only': ('rules.blood', '    if x != y { return if y { .Less } else { .Greater } }\n', '', 'reconcile_and_resolve'),
    'fill-in-from-oldest': ('rules.blood', 'match logins[b].updated_at.cmp(logins[a].updated_at) { .Equal => std.text.cmp(logins[b].id, logins[a].id), o => o }', 'match logins[a].updated_at.cmp(logins[b].updated_at) { .Equal => std.text.cmp(logins[a].id, logins[b].id), o => o }', 'reconcile_and_resolve'),
    'past-eleven': ('rules.blood', 'if login.password_history.len() + new.len() >= sync.vault.PASSWORD_HISTORY { break }', 'if login.password_history.len() + new.len() > sync.vault.PASSWORD_HISTORY { break }', 'reconcile_and_resolve'),
    'past-not-sorted': ('rules.blood', '    from.sort_by { (a: (u64, u64), b: (u64, u64)) -> std.Ordering => b.0.cmp(a.0) }\n', '', 'reconcile_and_resolve'),
    'past-of-copy-itself': ('rules.blood', 'p == login.password || p == copy.password ||', 'p == login.password ||', 'reconcile_and_resolve'),
    'two-codes-joined': ('rules.blood', 'if u.secret != t.secret { return false }', 'if false { return false }', 'reconcile_and_resolve'),
    # reconcile.blood
    'scan-tie-by-lower-id': ('reconcile.blood', '.Equal => std.text.cmp(found[i].record, v.record), x => x }', '.Equal => std.text.cmp(v.record, found[i].record), x => x }', 'reconcile_and_resolve'),
    'scan-drops-later-version': ('reconcile.blood', '.Err(_) => if !wrote(u, sealed) {', '.Err(_) => if true {', 'reconcile_and_resolve'),
    'merge-older-than-deletion': ('reconcile.blood', 'if e.updated_at > at { after.push(e.twin()) }', 'after.push(e.twin())', 'reconcile_and_resolve'),
    'copies-merge-too': ('reconcile.blood', ' || (copies && !sync.vault.merge.is_app_record(id)) { continue }', ' { continue }', 'reconcile_and_resolve'),
    'copies-app-records-not': ('reconcile.blood', '(copies && !sync.vault.merge.is_app_record(id))', 'copies', 'reconcile_and_resolve'),
    'custom-merged-again': ('reconcile.blood', 'if (match custom { .Some(c) => c == id, .None => false }) || ', 'if ', 'reconcile_and_resolve'),
    'custom-dated-now': ('reconcile.blood', '                e.updated_at = later(now, w.winners[i].entry.updated_at)\n', '                e.updated_at = now\n', 'reconcile_and_resolve'),
    'marker-left-full': ('reconcile.blood', '        if bare == w.winners[i].entry { continue }\n', '        if true { continue }\n', 'reconcile_and_resolve'),
    'marker-same-date': ('reconcile.blood', '        bare.updated_at = bare.updated_at + 1\n', '', 'reconcile_and_resolve'),
    'fold-taken-for-deletion': ('reconcile.blood', '        if w.winners[i].entry.updated_at == later(0, at) { continue }\n', '', 'reconcile_and_resolve'),
    'shared-host-deletion-counts': ('reconcile.blood', '        if one_site.contains(Login { host: s, user: key.user.clone() }) { return false }\n', '', 'reconcile_and_resolve'),
    'edit-newer-than-deletion-goes': ('reconcile.blood', 'if e.updated_at <= d.updated_at && e.id', 'if e.updated_at <= d.updated_at + 1 && e.id', 'reconcile_and_resolve'),
    'own-fold-edit-goes': ('reconcile.blood', ' && e.id != fold_edit_id(d.id, e.updated_at) {', ' {', 'reconcile_and_resolve'),
    'note-edit-of-deleted-kept': ('reconcile.blood', '.Some(at) => e.updated_at <= at, .None => false }\n    }\n    let .Some(n)', '.Some(at) => false, .None => false }\n    }\n    let .Some(n)', 'reconcile_and_resolve'),
    'released-edits-not-moved': ('reconcile.blood', '    edits_of_released_sites(mut w)\n', '', 'reconcile_and_resolve'),
    'released-edits-to-oldest': ('reconcile.blood', 'std.text.cmp(e.id, w.live[j].id) == .Greater, o => o == .Greater }', 'std.text.cmp(e.id, w.live[j].id) == .Greater, o => o == .Less }', 'reconcile_and_resolve'),
    'agent-change-a-login': ('reconcile.blood', 'if is_retire(v.entry) || v.entry.agent_change || went', 'if is_retire(v.entry) || went', 'reconcile_and_resolve'),
    'saves-dated-ahead-win': ('reconcile.blood', 'match std.num.min(a.entry.updated_at, now).cmp(std.num.min(b.entry.updated_at, now))', 'match a.entry.updated_at.cmp(b.entry.updated_at)', 'reconcile_and_resolve'),
    'taken-id-taken-again': ('reconcile.blood', 'if w.by_id.contains(id) || deleted', 'if deleted', 'reconcile_and_resolve'),
    'deleted-login-not-later': ('reconcile.blood', 'if d >= at { at = later(now, d) }', 'if d > at { at = later(now, d) }', 'reconcile_and_resolve'),
    'born-later-than-changed': ('reconcile.blood', 'std.num.min(chosen.entry.created_at, at) }', 'chosen.entry.created_at }', 'reconcile_and_resolve'),
    'same-save-asked-twice': ('reconcile.blood', 'if several && !seen.insert(hash_of(p.entry)) {', 'if false {', 'reconcile_and_resolve'),
    'same-save-lowest-stays': ('reconcile.blood', '    saves.sort_by { a, b => std.text.cmp(b.record, a.record) }', '    saves.sort_by { a, b => std.text.cmp(a.record, b.record) }', 'reconcile_and_resolve'),
    'label-waits': ('reconcile.blood', 'if w.live[i].label != label { w.relabel.push(', 'if false { w.relabel.push(', 'reconcile_and_resolve'),
    'held-line-when-notes': ('reconcile.blood', '        if !c.note_line { std.text.zeroize(mut p.entry.note_line) }\n', '', 'reconcile_and_resolve'),
    'held-factor-unnamed': ('reconcile.blood', 'second_factor: if c.second_factor { std.mem.replace(mut p.entry.second_factor, .None) } else { .None }', 'second_factor: std.mem.replace(mut p.entry.second_factor, .None)', 'reconcile_and_resolve'),
    'fold-into-later-login': ('reconcile.blood', 'if w.live[t].created_at > w.live[c].created_at || ', 'if ', 'reconcile_and_resolve'),
    'fold-across-released-sites': ('reconcile.blood', 'if i == c || sync.vault.sites.released_site(w.live[i].host) != site { continue }', 'if i == c { continue }', 'reconcile_and_resolve'),
    'fold-own-copy-first': ('reconcile.blood', 'if early.is_none() && released_copy(w.live[i])', 'if early.is_none() && w.live[i].id == s.0', 'reconcile_and_resolve'),
    'fold-dated-now': ('reconcile.blood', '        tombstone.updated_at = w.live[c].updated_at + 1\n', '        tombstone.updated_at = w.live[c].updated_at + 2\n', 'reconcile_and_resolve'),
    'fold-loses-history': ('reconcile.blood', '        let past = with_past_of(w.live[t], w.live[c])\n', '        let past: Option<sync.vault.entry.Entry> = .None\n', 'reconcile_and_resolve'),
    'fold-empties-notes': ('reconcile.blood', 'if copy.notes != to.notes && !copy.notes.is_empty()', 'if copy.notes != to.notes', 'reconcile_and_resolve'),
    'join-other-passwords': ('reconcile.blood', 'if to < at.len() && w.live[at[to]].password == w.live[at[from]].password { continue }', 'if to < at.len() { continue }', 'reconcile_and_resolve'),
    'join-retired': ('reconcile.blood', ' && e.retired_at == 0 && !e.password.is_empty()\n', ' && !e.password.is_empty()\n', 'reconcile_and_resolve'),
    'join-empty-passwords': ('reconcile.blood', ' && e.retired_at == 0 && !e.password.is_empty()\n', ' && e.retired_at == 0\n', 'reconcile_and_resolve'),
    'index-not-made-anew': ('reconcile.blood', '    w.by_login = Places {}\n    for i in 0..w.live.len()', '    for i in 0..0u64', 'reconcile_and_resolve'),
    'index-has-files-in-fold': ('reconcile.blood', '{ i => w.live[i].item.is_none() && w.live[i].file.is_none() }', '{ i => w.live[i].item.is_none() }', 'reconcile_and_resolve'),
    'ids-not-kept-for-saves': ('reconcile.blood', '    w.asked = !w.proposals.is_empty()\n', '', 'reconcile_and_resolve'),
    'join-deletes-by-newest': ('reconcile.blood', '        let at = later(0, e.updated_at)\n', '        let at = later(0, newest)\n', 'reconcile_and_resolve'),
    'join-not-filled-in': ('reconcile.blood', '    fill_in(mut one, logins)\n', '', 'reconcile_and_resolve'),
    'pending-names-the-gone': ('reconcile.blood', 'p.matches.retain { id => there.contains(id) }', 'p.matches.retain { id => true }', 'reconcile_and_resolve'),
    'entries-keep-stamps': ('reconcile.blood', '        e.stamps.clear()\n', '', 'reconcile_and_resolve'),
    'brought-back-still-deleted': ('reconcile.blood', '        let _ = w.out.deleted.remove(e.id)\n', '', 'reconcile_and_resolve'),
    'blob-of-live-gone': ('reconcile.blood', 'if !blobs.contains(f.blob) { let _ = old', 'if true { let _ = old', 'reconcile_and_resolve'),
    'resolve-retire-as-new': ('reconcile.blood', '.AddAsNew => if is_retire(w.proposals[i].entry) { .None } else {', '.AddAsNew => if false { .None } else {', 'reconcile_and_resolve'),
    'resolve-end-of-time': ('reconcile.blood', '    if current.updated_at == END { fail MALFORMED }\n', '', 'reconcile_and_resolve'),
    'resolve-updates-deleted': ('reconcile.blood', '    if current.deleted { fail .NoSuchRecord }\n', '', 'reconcile_and_resolve'),
    'resolve-retires-again': ('reconcile.blood', '        if current.retired_at != 0 {', '        if false {', 'reconcile_and_resolve'),
    'resolve-label-as-sent': ('reconcile.blood', 'if sync.vault.clean_label(p.label) is .Some(l) { e.label = l.clone() }', 'e.label = p.label.clone()', 'reconcile_and_resolve'),
    'resolve-no-title': ('reconcile.blood', '                item.title = sync.vault.entry.own(t)\n', '', 'reconcile_and_resolve'),
    'resolve-no-history': ('reconcile.blood', '    sync.vault.carry_password_history(mut e, current, now)\n', '', 'reconcile_and_resolve'),
    'resolve-keeps-the-save': ('reconcile.blood', '    log.retire_all(vault, u, [record.clone()])?\n', '', 'reconcile_and_resolve'),
    # retire_all in log.blood
    'retire-order': ('log.blood', '    sorted.sort_by { a, b => std.text.cmp(a, b) }\n', '', 'reconcile_and_resolve'),
    'retire-merges-early': ('log.blood', 'let merge = log.batches.len() > MERGE_BATCHES +', 'let merge = log.batches.len() >= MERGE_BATCHES +', 'many_batches'),
    'retire-1025-a-batch': ('log.blood', 'std.num.min(at + BATCH_IDS, sorted.len())', 'std.num.min(at + BATCH_IDS + 1, sorted.len())', 'many_batches'),
    'retire-keeps-small-batches': ('log.blood', '    if merge { log.drop_unnamed_batches() }\n', '', 'many_batches'),
    'retire-full-batches-not-counted': ('log.blood', 'MERGE_BATCHES + log.retired.len() / BATCH_IDS', 'MERGE_BATCHES', 'many_batches'),
}


files = {t: os.path.basename(p)[:-3] for p in glob.glob(os.path.join(HERE, 'tests/*.rs')) for t in re.findall(r'#\[test\]\nfn (\w+)', open(p).read())}


def one(scratch, env, name):
    file, old, new, test = FAULTS[name]
    pkg, lib = os.path.join(scratch, name, 'pkg'), os.path.join(scratch, name, 'lib')
    shutil.rmtree(os.path.join(scratch, name), ignore_errors=True)
    shutil.copytree(os.path.join(scratch, 'sync'), pkg, ignore=shutil.ignore_patterns('.blood'))
    path = os.path.join(pkg, file)
    text = open(path).read()
    if text.count(old) != 1:
        return name, test, f'NOT MADE: the text is there {text.count(old)} times', False
    open(path, 'w').write(text.replace(old, new))
    built = subprocess.run([os.path.join(HERE, 'build-blood.sh')], env=dict(env, VY_PKG=pkg, VY_OUT=lib), capture_output=True, text=True)
    if built.returncode:
        return name, test, 'NOT BUILT: ' + (built.stdout + built.stderr)[-400:], False
    target = os.path.join(scratch, f'target-{env["SLOT"]}')
    run = subprocess.run(['cargo', 'test', '--offline', '--profile', 'diff', '--test', files[test], test, '--', '--nocapture'],
                         cwd=os.path.join(scratch, 'harness'), env=dict(env, VY_BLOOD_LIB_DIR=lib, CARGO_TARGET_DIR=target), capture_output=True, text=True)
    shutil.rmtree(os.path.join(scratch, name))
    found = re.search(rf'^{test}: cases=\d+ compared=(\d+) mismatches=(\d+)', run.stdout, re.M)
    if not found:
        return name, test, 'NO RESULT: ' + run.stderr[-300:], False
    caught = int(found[2]) > 0
    return name, test, f'{found[2]} / {found[1]}' + ('' if caught else ' **NOT CAUGHT**'), caught


def main():
    scratch = os.path.abspath(sys.argv[1])
    assert not scratch.startswith(REPO + os.sep), 'a scratch folder outside the repo'
    names = sys.argv[2:] or list(FAULTS)
    jobs = int(os.environ.get('VY_JOBS', '4'))
    env = dict(os.environ, VY_PERCENT=os.environ.get('VY_PERCENT', '5'), VY_THREADS='1', VY_STOP='3', VY_TRIES='30', CARGO_BUILD_JOBS='2')

    # The harness as it is now, so that work on it does not disturb this.
    shutil.rmtree(os.path.join(scratch, 'harness'), ignore_errors=True)
    shutil.copytree(HERE, os.path.join(scratch, 'harness'), ignore=shutil.ignore_patterns('core-tests', 'results', 'target'))
    # What src/bin/secrets.rs takes from beside it.
    os.makedirs(os.path.join(scratch, 'harness-ct'), exist_ok=True)
    shutil.copy(os.path.join(REPO, 'harness-ct/heap.rs'), os.path.join(scratch, 'harness-ct'))
    shutil.rmtree(os.path.join(scratch, 'sync'), ignore_errors=True)
    shutil.copytree(os.path.join(REPO, 'blood/sync'), os.path.join(scratch, 'sync'), ignore=shutil.ignore_patterns('.blood'))
    # Each lane starts from what run-tests.py built, not from nothing.
    for k in range(jobs):
        to = os.path.join(scratch, f'target-{k}')
        if not os.path.exists(to):
            subprocess.run(['cp', '-a', os.path.join(REPO, 'target/m-sync'), to], check=True)

    def lane(k):
        out = []
        for n in names[k::jobs]:
            out.append(one(scratch, dict(env, SLOT=str(k)), n))
            print(f'{n}: {out[-1][2]}', file=sys.stderr, flush=True)
        return out

    print('| Fault | Test | Mismatches / comparisons |\n|---|---|---|', flush=True)
    with ThreadPoolExecutor(jobs) as pool:
        found = {r[0]: r for lane_ in pool.map(lane, range(jobs)) for r in lane_}
    for n in names:
        print(f'| {n} | {found[n][1]} | {found[n][2]} |')
    missed = [n for n in names if not found[n][3]]
    print(f'{len(names) - len(missed)} of {len(names)} caught', *missed)
    sys.exit(bool(missed))


main()
