/* The reverse seam: Vulti's cryptography, in Rust, as C functions for a core
 * written in Blood. Implemented by crypto-seam/ (Rust), declared for Blood in
 * blood/cryp/cryp.blood. What each function is in Vulti, and why this set:
 * reports/phase-6/seam.md.
 *
 * No function here is a construction of its own: each is one call of an
 * existing function of vulti-core, or of the crate vulti-core calls, with the
 * parameters Vulti uses. Changing a parameter changes a stored format.
 *
 * RETURN VALUE  Always int64_t. 0 or more: done; a length, a handle (always
 * more than 0) or 0, as each function says. Less than 0: one of the VC_*
 * codes, and then nothing in `out` is of use (it is untouched, or wiped).
 * The codes are far from the forward seam's -1 and -2, so that neither can be
 * taken for the other. No call unwinds, whatever its arguments.
 *
 * BUFFERS  Every buffer is the caller's, and lent for the call only: nothing
 * is allocated across the boundary and no pointer is kept. A null pointer
 * with length 0 is empty; with any other length it is VC_BAD_ARG, as is a
 * length no object can have. An output may share no byte with an input
 * (VC_BAD_ARG); inputs may with each other. An output may be larger than the
 * result; one too small is VC_TOO_SMALL, with nothing written.
 *
 * SECRETS  A key stays on this side, and the caller holds a handle. Bytes that
 * are secret cross in these places only, and whoever's buffer it is wipes it:
 *   plaintext, into the two seals and out of the two opens;
 *   a file's key, as hex (vc_file_key_*), because the entry stores it;
 *   the bytes of vc_random, if the caller keeps them secret.
 * What this side makes on the way it wipes, but for what the crates below it
 * leave on the stack (reports/phase-6/seam.md, "What is not wiped").
 *
 * HANDLES  A uint64_t under 2^63, never 0. At most 4,096 at a time (VC_FULL).
 * One that was released, or never made, is VC_BAD_HANDLE for ever: a handle's
 * number is not used again. One of another kind is VC_WRONG_KIND. Any thread
 * may use and release any handle; one released during a call on another thread
 * is wiped when that call ends. Release each exactly once with vc_release.
 *
 * A Blood trap skips `defer`, so a call into Blood that trapped can leave
 * handles behind. Whoever calls Blood takes vc_mark() before such a call, and
 * after a trap calls vc_release_since(mark) on the same thread.
 */
#ifndef VC_CRYPTO_H
#define VC_CRYPTO_H

#include <stddef.h>
#include <stdint.h>

/* The caller's fault. */
#define VC_BAD_ARG (-101)    /* a pointer, a length or an overlap */
#define VC_TOO_SMALL (-102)  /* `out` */
#define VC_BAD_HANDLE (-103) /* 0, released, or never made */
#define VC_WRONG_KIND (-104) /* a handle, of something else */
#define VC_FULL (-105)       /* 4,096 handles are held */
/* What the operation says. */
#define VC_MALFORMED (-111)  /* Error::Malformed */
#define VC_DECRYPT (-112)    /* Error::Decrypt: it does not verify */
#define VC_BAD_POINT (-113)  /* Error::BadPoint */
#define VC_BAD_INPUT (-114)  /* hash-to-curve refuses it */
#define VC_DEVICE (-115)     /* Error::DeviceKey: the host's key said no */
/* This side's. */
#define VC_NO_RANDOM (-121)  /* the system gives no random bytes */
#define VC_INTERNAL (-122)   /* a fault in here */

#ifdef __cplusplus
extern "C" {
#endif

/* 1. Raised by a change that breaks a caller. */
int64_t vc_version(void);

/* ---- handles ---- */

/* 0. What it stood for is wiped. */
int64_t vc_release(uint64_t handle);
/* A mark: handles made from now on are newer. */
int64_t vc_mark(void);
/* Releases the handles this thread made since `mark`: how many. */
int64_t vc_release_since(uint64_t mark);
/* How many handles are held, by all threads. For tests. */
int64_t vc_live(void);

/* ---- random bytes: the system's ---- */

/* Fills `out`, 1 MiB at most (else VC_BAD_ARG): out_len. */
int64_t vc_random(uint8_t *out, size_t out_len);

/* ---- SHA-256 ---- */

/* 32. */
int64_t vc_sha256(const uint8_t *data, size_t data_len, uint8_t *out, size_t out_cap);
/* The same in parts: a handle; 0; 32, and the handle is released. When
 * vc_sha256_finish is VC_TOO_SMALL the hash is as it was. */
int64_t vc_sha256_new(void);
int64_t vc_sha256_update(uint64_t hash, const uint8_t *data, size_t data_len);
int64_t vc_sha256_finish(uint64_t hash, uint8_t *out, size_t out_cap);

/* ---- HMAC and HKDF, with SHA-256 ----
 * `key`: a key's handle. `shared`: the handle of vc_device_ecdh's answer. */

/* 32. */
int64_t vc_hmac_sha256(uint64_t key, const uint8_t *data, size_t data_len, uint8_t *out,
                       size_t out_cap);
/* 0, or VC_DECRYPT when `tag` is not data's whole tag. In constant time. */
int64_t vc_hmac_sha256_verify(uint64_t key, const uint8_t *data, size_t data_len,
                              const uint8_t *tag, size_t tag_len);

/* HKDF without salt, 32 bytes under the label `info`. As bytes, for a tag that
 * is stored in the open: 32. */
int64_t vc_hkdf_tag(uint64_t shared, const uint8_t *info, size_t info_len, uint8_t *out,
                    size_t out_cap);
/* As a key: its handle. Never ask vc_hkdf_tag for a key's label. */
int64_t vc_hkdf_key(uint64_t shared, const uint8_t *info, size_t info_len);

/* ---- a file's key (blob.rs) ----
 * The only keys that can be had as bytes; vc_hkdf_key's cannot. */

/* A new one: its handle. */
int64_t vc_file_key_random(void);
/* From 64 hex digits of either case, else VC_MALFORMED: its handle. */
int64_t vc_file_key_from_hex(const uint8_t *text, size_t text_len);
/* 64 digits, lower case: 64. */
int64_t vc_file_key_to_hex(uint64_t key, uint8_t *out, size_t out_cap);

/* ---- XChaCha20-Poly1305 ----
 * Sealed: a nonce of 24 bytes, the ciphertext, a tag of 16. The nonce is
 * random and made in here; a caller cannot choose one. */

/* plain_len + 40. */
int64_t vc_xchacha_seal(uint64_t key, const uint8_t *aad, size_t aad_len, const uint8_t *plain,
                        size_t plain_len, uint8_t *out, size_t out_cap);
/* sealed_len - 40 (0 for an empty plaintext). Shorter than 40 is
 * VC_MALFORMED. `out` needs room for the plaintext before it is opened. */
int64_t vc_xchacha_open(uint64_t key, const uint8_t *aad, size_t aad_len, const uint8_t *sealed,
                        size_t sealed_len, uint8_t *out, size_t out_cap);

/* ---- P-256, and a device's key ----
 * A point goes in as SEC1, 33 or 65 bytes. It comes out compressed, as 33, or
 * uncompressed, as 65, into room for 65 or more: the way to give it back to
 * this seam, which then has no square root to take. */

/* A public key checked, and given back: 33 or 65. */
int64_t vc_p256_point(const uint8_t *bytes, size_t bytes_len, uint8_t *out, size_t out_cap);

/* `data` hashed to the curve (RFC 9380, P256_XMD:SHA-256_SSWU_RO_) under the
 * tag `suite`: 33 or 65. An empty suite is VC_BAD_INPUT. */
int64_t vc_p256_hash_to_point(const uint8_t *suite, size_t suite_len, const uint8_t *data,
                              size_t data_len, uint8_t *out, size_t out_cap);

/* The host's own key (Secure Enclave, Keystore), given to this side once by
 * the app and never by Blood: a handle. `ecdh` reads the 65 bytes at `peer`
 * (uncompressed), writes the 32-byte x-coordinate of the shared point at `x`
 * and returns 0; anything else is VC_DEVICE. It is called on the thread that
 * asked, with no lock held, so it may wait for the user and may call this
 * seam. It must not unwind, and it and `ctx` must be good on any thread until
 * the handle is released and its calls have ended. */
typedef int32_t (*vc_ecdh_fn)(void *ctx, const uint8_t *peer, uint8_t *x);
int64_t vc_device_new(vc_ecdh_fn ecdh, void *ctx);

/* One operation of the device's key: a handle of its answer, for vc_hkdf_* and
 * vc_seal_open. The answer itself never leaves this side. */
int64_t vc_device_ecdh(uint64_t device, const uint8_t *peer, size_t peer_len);

/* ---- the P-256 seal (vulti_core::seal) ----
 * Sealed: an ephemeral point of 33 bytes, the ciphertext, a tag of 16. */

/* seal::seal: plain_len + 49. */
int64_t vc_seal(const uint8_t *recipient, size_t recipient_len, const uint8_t *aad,
                size_t aad_len, const uint8_t *plain, size_t plain_len, uint8_t *out,
                size_t out_cap);
/* seal::ephemeral_of, what the device's key is asked about: 33 or 65. */
int64_t vc_seal_ephemeral(const uint8_t *sealed, size_t sealed_len, uint8_t *out, size_t out_cap);
/* seal::open_with_x, with that answer: sealed_len - 49 (0 for an empty
 * plaintext). `out` needs room for the plaintext before it is opened. */
int64_t vc_seal_open(uint64_t shared, const uint8_t *own_public, size_t own_public_len,
                     const uint8_t *aad, size_t aad_len, const uint8_t *sealed,
                     size_t sealed_len, uint8_t *out, size_t out_cap);

#ifdef VC_TEST_MODE
/* ---- test mode: only in a library built with the feature `test-mode` ----
 * For harnesses. A library that ships has none of these symbols
 * (crypto-seam/tests/release.rs). */

/* This thread's random bytes are now the seed's own, then SHA-256(seed ||
 * u64 LE counter) from 0 on. An empty seed: the system's again. */
int64_t vc_test_seed(const uint8_t *seed, size_t seed_len);
/* A device key in memory, from its 32 bytes: a handle; its public half: 33. */
int64_t vc_test_device(const uint8_t *secret, size_t secret_len);
int64_t vc_test_device_public(const uint8_t *secret, size_t secret_len, uint8_t *out,
                              size_t out_cap);
/* A handle of the caller's bytes: `kind` 0 a key, 1 a device key's answer. */
int64_t vc_test_secret(uint64_t kind, const uint8_t *bytes, size_t bytes_len);
/* Panics in here (0, 1: VC_NO_RANDOM's, 2: a payload that panics itself). */
int64_t vc_test_panic(uint64_t how);
#endif

#ifdef __cplusplus
}
#endif

#endif
