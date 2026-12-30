/* The seam for vulti-core's `blob` module: files, each under a key of its own.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness/blob/src/lib.rs) and the Blood port (blood/blob), which has its
 * cryptography from seam/crypto.h. Buffers are the caller's; nothing is
 * allocated across the boundary and no pointer is kept after a call returns.
 *
 * Return value: the number of bytes written to `out` (at least 1), or
 *   VB_NONE       an input that is not what is said here: a caller's fault
 *   VB_TOO_SMALL  `out_cap` is too small. Nothing was written, no random byte
 *                 drawn. Ask again with more room.
 *   0             the call trapped (Blood only; blood_last_trap_code()).
 *                 A trap skips clean-up: vc_mark() before, and after a trap
 *                 vc_release_since(mark) (seam/crypto.h).
 *
 * RESULT, unless a function says otherwise: a byte 0 and then what it gives, or
 * one byte alone, vulti-core's error:
 *   1 Malformed   2 Decrypt   3 BadPoint   4 DeviceKey   5 BadVaultName
 *   6 FileTooLarge   7 a fault of the seam below (Blood only)
 *
 * SECRETS  a file and its key. The key crosses here as the hex digits an entry
 * stores, and is nowhere else in Blood's memory. `out` and the inputs are the
 * caller's to wipe. Neither side prints or logs any.
 */
#ifndef VB_BLOB_H
#define VB_BLOB_H

#include <stddef.h>
#include <stdint.h>

#ifndef VB_NONE
#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* folder_path: UTF-8 in (else VB_NONE) and out. */
int32_t vb_blob_folder_path(const uint8_t *folder, size_t folder_len,
                            uint8_t *out, size_t out_cap);

/* blob_id: 64 hex digits. */
int32_t vb_blob_id(const uint8_t *sealed, size_t sealed_len, uint8_t *out, size_t out_cap);

/* is_blob_id: a byte 1 or 0, alone. */
int32_t vb_blob_is_id(const uint8_t *id, size_t id_len, uint8_t *out, size_t out_cap);

/* seal_file. Gives the blob's id (64 hex digits), the key (64 hex digits) and
 * the blob (plain_len + 40 bytes). At most 16 MiB, else FileTooLarge. */
int32_t vb_blob_seal(const uint8_t *plain, size_t plain_len, uint8_t *out, size_t out_cap);

/* open_file. `size`, `id` and `key` are the entry's. Needs room for
 * sealed_len - 39 bytes. */
int32_t vb_blob_open(uint64_t size, const uint8_t *id, size_t id_len,
                     const uint8_t *key, size_t key_len,
                     const uint8_t *sealed, size_t sealed_len, uint8_t *out, size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif
