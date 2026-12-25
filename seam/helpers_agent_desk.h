// The desktop app's 20 agent tools (rotations) in Blood
// (blood/helpers/agent/desk*.blood), and what they ask of the core. They go
// through the two functions the agent has already (helpers_agent.h):
// vh_agent_call and vh_agent_take. No cryptography, no random number and no
// part of the vault's format is on the Blood side.
//
// Everything is fields: each its length (u32, big-endian) and its bytes. A
// number is decimal text. A request is a name and its arguments. An answer is
// "ok" and results, or "no" and "locked" or "failed". "-> x?" is one result or
// none.
//
// ---- The vault, as last read or proposed to
//
// read                                  -> vault, or no
// password(login, index)                -> text?   index 0 the login's, 1.. earlier
// same(login, password)                 -> 1?      the login's password is this
// pending_same(record, password)        -> 1?
// pending_password(record)              -> text?
// health(now, login...)                 -> for each, of "w" weak "r" reused "o" old
// code(login, now)                      -> its one-time code?
// save(id, host, username, notes, label, has, method, detail, page, retired,
//      updated, code kind, code, alternate host...)
//                                          these fields of the entry, as it was
//                                          read, are now so. has: "2" a second
//                                          factor (method, detail), "u" a page.
//                                          code kind: "" none new, "uri", "key"
// add(id, type, title, secret, notes, now) a new secret key or secure note
// resolve(record[, login])                 a pending save: kept as the login's
//                                          password, or thrown away
//
// vault: session, vault's id, how many entries, each: id, host, username,
//   notes, label, flags, method, detail, page, retired, updated, how many
//   alternate hosts, those; then how many pending saves, each: record, host,
//   username, flags, saved at, how many logins it is for, those. Deleted
//   entries are left out, and there is no password in it.
//   Flags of an entry: 2 second factor, u page, f file, i item, k passkey,
//   p password, c one-time code, q quick. Of a save: e edit, r retire, a an
//   agent's, p password.
//
// ---- The core's rules
//
// random(n)                    -> n random bytes in hex
// site(host)                   -> site?    of a login's host (site_of_login)
// page_site(host)              -> site?    of a page's host (normalize_host)
// clean(address)               -> host
// typed_host(address)          -> host?
// without_www(host)            -> host
// login_page(address, site)    -> page?    (normalize_login_url)
// change_url(host)             -> url?     (change_password_url)
// alt_hosts(host, alternate...) -> those kept (clean_alt_hosts)
// label(text)                  -> label?   (clean_label)
// note_line(notes, line)       -> notes    (with_note_line)
// lower(text)                  -> text
// is_code(kind, text, issuer, account) -> 1?  kind "uri" or "key"
//
// ---- What a call waits for, and its answer (Desk.answer)
//
// ask(reason, then for each login: id, site, username, age in days, flags of
//     "w" "r" "o" "2", start page, method, detail, label, notes)
//                              -> minutes, the logins picked; no: none
// confirm(username, old site, new site) -> "1" yes, "0" no; no: no answer
// password(characters "1" or "0", how many or "", symbols "1" or "0") -> text
// propose(id, host, username, password, quick "1" or "0", now) -> vault
#include <stdint.h>

// ---- Blood gives this. 0 is a trap (blood_last_trap_msg says which).

// For the harness. Does what "desk.next" gives until that is "stop", and hands
// over what came of each with the next "desk.next". Gives 1.
//
// desk.next(result) -> new(version) | message(bytes, now) | page(host, now) |
//   end(now) | answer(call, answer, now) | give_up(call) | locked |
//   filled(rotation, flags of "u" "c" "o" "r" "a" "l" "e" "k", new, reason, now) |
//   restore(now, state) | stop
// result: reply, bytes | page, bytes | waits, call, question | done, then state.
// state: "" for no access, or fields: until, vault, how many entries made,
//   those, how many logins, each: id, site, username, and three lists (how
//   many, those) of sites, those said yes to, and those refused. Then "1" when
//   something changed since the last.
int32_t vb_desk_run(void);
