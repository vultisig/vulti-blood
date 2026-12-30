/* The seam for vulti-core's `share` module: what is sealed to a device's key.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness/share/src/lib.rs) and the Blood port (blood/share), which has its
 * cryptography from seam/crypto.h. Buffers are the caller's; nothing is
 * allocated across the boundary and no pointer is kept after a call returns.
 *
 * Return value: the number of bytes written to `out` (at least 1), or
 *   VB_NONE       an input that is not what is said here: a caller's fault
 *   VB_TOO_SMALL  `out_cap` is too small. Nothing was written, no random byte
 *                 drawn and no approval asked for, but where a function
 *                 says otherwise. Ask again with more room.
 *   0             the call trapped (Blood only; blood_last_trap_code()).
 *                 A trap skips clean-up: vc_mark() before, and after a trap
 *                 vc_release_since(mark) (seam/crypto.h).
 *
 * RESULT, unless a function says otherwise: a byte 0 and then what it gives, or
 * one byte alone, vulti-core's error:
 *   1 Malformed   2 Decrypt   3 BadPoint   4 DeviceKey   5 BadVaultName
 *   6 FileTooLarge   7 a fault of the seam below (Blood only)
 *
 * A device's key (`device`) is a handle of vc_device_new. The Rust reference takes
 * the number of a key of its own instead.
 *
 * SECRETS  a package and a note. What a call makes of them it wipes; `out` and
 * the inputs are the caller's to wipe.
 * Neither side prints or logs any.
 */
#ifndef VB_SHARE_H
#define VB_SHARE_H

#include <stddef.h>
#include <stdint.h>

#ifndef VB_NONE
#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* seal_to_device. `recipient`: a P-256 point, 33 or 65 bytes. Gives plain_len + 49
 * bytes. */
int32_t vb_share_seal(const uint8_t *recipient, size_t recipient_len,
                      const uint8_t *plain, size_t plain_len, uint8_t *out, size_t out_cap);

/* open_with_device: one operation of the device's key, one approval. `own` is its
 * public half. Needs room for sealed_len - 48 bytes. */
int32_t vb_share_open(uint64_t device, const uint8_t *own, size_t own_len,
                      const uint8_t *sealed, size_t sealed_len, uint8_t *out, size_t out_cap);

/* UnsyncedNote::seal. NOTE: site, username, kind and by, each a u32 length and
 * UTF-8; u64 at. (Integers in frames are little-endian.) */
int32_t vb_share_note_seal(const uint8_t *recipient, size_t recipient_len,
                           const uint8_t *note, size_t note_len, uint8_t *out, size_t out_cap);

/* UnsyncedNote::open: gives a NOTE. How long it is only opening it says, so
 * VB_TOO_SMALL can come after the approval: sealed_len bytes and 25 are always
 * enough. */
int32_t vb_share_note_open(uint64_t device, const uint8_t *own, size_t own_len,
                           const uint8_t *sealed, size_t sealed_len,
                           uint8_t *out, size_t out_cap);

/* digest. `parts`: u32 count, then for each a u32 length and its bytes. Gives 64
 * hex digits. */
int32_t vb_share_digest(const uint8_t *parts, size_t parts_len, uint8_t *out, size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif
