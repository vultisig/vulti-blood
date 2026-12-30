/* The seam for vulti-core's `vaults` module: blind vault slots, and vault names in QR codes.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness/vaults/src/lib.rs) and the Blood port (blood/vaults), which has its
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
 * Text is UTF-8; anything else is VB_NONE.
 *
 * SECRETS  a vault's state (`plain`), its slot's key, which is only ever a
 * handle, and, on the device, that a name has a vault. What a call makes of a
 * state it wipes; `out` and the inputs are the caller's to wipe.
 * Neither side prints or logs any.
 */
#ifndef VB_VAULTS_H
#define VB_VAULTS_H

#include <stddef.h>
#include <stdint.h>

#ifndef VB_NONE
#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* normalize_vault_name: UTF-8 in and out. */
int32_t vb_vaults_normalize(const uint8_t *name, size_t name_len, uint8_t *out, size_t out_cap);

/* VaultSlot::derive: one operation of the device's key, one approval. Gives the
 * tag, 64 hex digits, and the handle of the slot's key, a u64: 73 bytes with the
 * first. The caller releases the key with vc_release when the vault locks. */
int32_t vb_vaults_derive(uint64_t device, const uint8_t *name, size_t name_len,
                         uint8_t *out, size_t out_cap);

/* VaultSlot::derive_decoy, the same. */
int32_t vb_vaults_derive_decoy(uint64_t device, uint8_t *out, size_t out_cap);

/* VaultSlot::seal, with what `derive` gave. Gives 40 bytes and a multiple of 4096:
 * the least that holds plain_len + 4. */
int32_t vb_vaults_seal(uint64_t key, const uint8_t *tag, size_t tag_len,
                       const uint8_t *plain, size_t plain_len, uint8_t *out, size_t out_cap);

/* VaultSlot::open. Needs room for blob_len - 39 bytes, though it gives fewer. */
int32_t vb_vaults_open(uint64_t key, const uint8_t *tag, size_t tag_len,
                       const uint8_t *blob, size_t blob_len, uint8_t *out, size_t out_cap);

/* decoy: a tag, 64 hex digits, and a blob. Needs room for 131,177 bytes, the
 * longest there is. */
int32_t vb_vaults_decoy(uint8_t *out, size_t out_cap);

/* qr_with_vault. */
int32_t vb_vaults_qr(const uint8_t *offer, size_t offer_len,
                     const uint8_t *name, size_t name_len, uint8_t *out, size_t out_cap);

/* qr_with_route. */
int32_t vb_vaults_qr_route(const uint8_t *offer, size_t offer_len,
                           const uint8_t *name, size_t name_len,
                           const uint8_t *route, size_t route_len, uint8_t *out, size_t out_cap);

/* split_qr_route. Gives the offer and the name, each a u32 length and UTF-8; then
 * a byte 0, or a byte 1 and the route, as they are. (Integers are
 * little-endian.) */
int32_t vb_vaults_split_qr(const uint8_t *text, size_t text_len, uint8_t *out, size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif
