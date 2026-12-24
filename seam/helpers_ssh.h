/* The SSH agent library in Blood (blood/helpers/ssh_agent), as its harness
 * calls it, and what it calls back. The rules are the forward seam's
 * (PORTING.md): i32 results; a length, -1 for no result, -2 when `out` is too
 * small, 0 only after a trap. An SSH string is a big-endian u32 length and its
 * bytes. Nothing here is a secret but what a client sends an agent unasked. */
#ifndef VB_HELPERS_SSH_H
#define VB_HELPERS_SSH_H

#include <stddef.h>
#include <stdint.h>

/* The length a frame's 4-byte header gives, or -1: the connection ends. */
int32_t vb_ssh_body_length(const uint8_t *header, size_t header_len);
/* 1: list. 2: sign, then two strings, the key's blob and the data. 3: other. */
int32_t vb_ssh_request(const uint8_t *body, size_t body_len, uint8_t *out, size_t out_cap);
/* A request body to its answer, a whole frame. */
int32_t vb_ssh_reply(const uint8_t *body, size_t body_len, uint8_t *out, size_t out_cap);
/* What the bytes are for that key. 1: a sign-in: the user, a string; then 0, or
 * 1 and the host's key, a string. 2: a signature: the namespace, a string.
 * 3: not signable. 4: no key of ours. */
int32_t vb_ssh_signable(const uint8_t *data, size_t data_len, const uint8_t *key, size_t key_len, uint8_t *out, size_t out_cap);
int32_t vb_ssh_key_line(const uint8_t *blob, size_t blob_len, const uint8_t *comment, size_t comment_len, uint8_t *out, size_t out_cap);
int32_t vb_ssh_key_line_blob(const uint8_t *line, size_t line_len, uint8_t *out, size_t out_cap);
int32_t vb_ssh_fingerprint(const uint8_t *blob, size_t blob_len, uint8_t *out, size_t out_cap);
/* kind 1: Ed25519 (a key of 32 bytes); 2: ECDSA P-256 (65, X9.63).
 * A signature is 64 bytes: R and S, or r and s. */
int32_t vb_ssh_blob(uint32_t kind, const uint8_t *key, size_t key_len, uint8_t *out, size_t out_cap);
int32_t vb_ssh_signature(uint32_t kind, const uint8_t *signature, size_t signature_len, uint8_t *out, size_t out_cap);
/* Serves one connected socket until it ends, and closes it. Any thread. */
int32_t vb_ssh_serve(int32_t client);

/* What stands for Vulti's core; the harness implements them. The library holds
 * no key and computes no curve, hash or signature. */
/* The keys offered: a blob and a name for each, strings. Gives the length. */
int64_t vh_ssh_keys(uint8_t *out, size_t out_cap);
/* 1 when the 65 bytes are a point of P-256. */
int64_t vh_ssh_on_curve(const uint8_t *point, size_t point_len);
int64_t vh_ssh_sha256(const uint8_t *data, size_t data_len, uint8_t *out, size_t out_cap);
/* Signs `data`, which passed the rules, with the key of that blob: 64, or less
 * when it is declined. `shown`: the key's name, a string, then what the user is
 * asked, as vb_ssh_signable gives it. */
int64_t vh_ssh_sign(const uint8_t *key, size_t key_len, const uint8_t *shown, size_t shown_len, const uint8_t *data, size_t data_len, uint8_t *out, size_t out_cap);

#endif
