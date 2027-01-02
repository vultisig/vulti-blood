// What vulti-agent in Blood (blood/helpers/agent_net) asks of Vulti's core:
// every key, every primitive, the vault's and the packages' formats. The core in
// Blood answers (own.blood). Before it, and no longer in the program,
// harness-agent-net/src/seam.rs did, over vulti-ffi: the functions the original
// (Kotlin) calls.
//
// A call and its answer are fields, each its length (u32, big-endian) and its
// bytes. A call: its name, then its arguments. An answer: "ok" and the results,
// or "no", which error it was (VultiError's name, or "io") and its text as the
// original shows it. Numbers and handles are decimal text. Secret keys never
// cross; handles stand for sessions, packages and grants.
//
//   keys.load dir                      -> device public key
//   key.authorize ms
//   slots.decoys                       -> tag, blob, ...
//   random n                           -> bytes          sha256 bytes -> digest
//   scan text                          -> purpose, qr, session id, tailcat address or "", identity
//   session.respond qr [pin ...]       -> handle, response   (no pin: any peer)
//   session.finish handle message      -> peer identity      (the handle is the session's now)
//   session.seal handle plain          -> sealed         session.open handle sealed -> plain
//   package.open own_key sealed        -> handle, vault, member, from, version, seq, logins, sites (key operations),
//                                         n roster, (id, identity)*, n note keys, key*, n blobs, id*
//   package.logins handle              -> count, 9 fields a login, then 8 an ask-first one (helpers_agent.h "opened")
//   package.sites handle               -> site, ...
//   package.find handle query          -> 6 fields a login (helpers_agent.h "find")
//   package.build handle most_ms       -> how many keys were asked so far, then the quick store when it is done
//   quick.find store query             -> as package.find
//   quick.upsert store host edit_of username password notes -> store   (store "new": none yet)
//   entry.seal vault now_s, then the 13 of "save" (helpers_agent.h) -> sealed, its id in the owner's vault or ""
//   vault.check vault
//   note.seal key site username kind at -> sealed
//   grant.open own_key sealed          -> handle, id, member, until, purpose, n, id*
//   grant.refresh handle newer         -> the ids whose values changed   grant.only handle [id ...] -> the ids left
//   grant.seal handle own_key          -> sealed again, for the disk
//   grant.login handle id              -> kind, password, notes, passphrase, public
//   blob.id bytes                      -> id
//   blob.most                          -> the most bytes one may have
//   drop handle
//   site.typed, site.login, site.query text -> host or nothing
//   host.name                          -> this computer's
//   labels, methods; label.clean, label.name text; note.line notes line; words n symbols
#include <stdint.h>

// Runs a call; its answer's length. The answer waits for vh_agentnet_take.
int64_t vh_agentnet_call(const uint8_t *request, uint64_t len);
// The answer to the last call on this thread, once; wiped on the Rust side.
void vh_agentnet_take(uint8_t *out, uint64_t cap);
