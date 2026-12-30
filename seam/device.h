/* The seam for vulti-core's `device` module: packages between the devices of one vault.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness/device/src/lib.rs) and the Blood port (blood/device), which has its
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
 * ENTRIES: u32 count, then per entry a u32 length and its JSON, as Vulti stores
 * it. DOMAINS: u32 count, then per name a u32 length, the name, a u32 length,
 * its registrable domain: for every host and alternate host of the entries, as
 * in seam/merge.h. (Integers are little-endian.) The reference asks its own
 * list; the Blood library gives VB_NONE when it needs a name that is not there.
 *
 * SECRETS  a package, and in entries every kind of secret there is. What a
 * call makes of them it wipes; `out` and the inputs are the caller's to wipe.
 * Neither side prints or logs any.
 */
#ifndef VB_DEVICE_H
#define VB_DEVICE_H

#include <stddef.h>
#include <stdint.h>

#ifndef VB_NONE
#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* seal_to_own_device. `recipient`: a P-256 point, 33 or 65 bytes. Gives
 * plain_len + 49 bytes. */
int32_t vb_device_seal(const uint8_t *recipient, size_t recipient_len,
                       const uint8_t *plain, size_t plain_len, uint8_t *out, size_t out_cap);

/* open_on_own_device: one operation of the device's key, one approval. `own` is
 * its public half. Needs room for sealed_len - 48 bytes. */
int32_t vb_device_open(uint64_t device, const uint8_t *own, size_t own_len,
                       const uint8_t *sealed, size_t sealed_len, uint8_t *out, size_t out_cap);

/* quick_view: ENTRIES in and, with no byte before them, out. */
int32_t vb_device_quick_view(const uint8_t *entries, size_t entries_len,
                             const uint8_t *domains, size_t domains_len,
                             uint8_t *out, size_t out_cap);

/* changed_since. `mine`: u32 count, then each id, a u32 length and UTF-8. Gives a
 * u32 and nothing else. */
int32_t vb_device_changed_since(const uint8_t *entries, size_t entries_len, uint64_t seen,
                                const uint8_t *mine, size_t mine_len,
                                uint8_t *out, size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif
