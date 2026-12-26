// Vulti's device keys, held by CryptoKit: DeviceKeys.swift behind C, for Blood (blood/ui_keys/keys.blood).
// Decision 36: the one Swift file that stays, because only CryptoKit opens the keys that are already stored.
//
// `kind`: 1 identity (signs), 2 quick key (agrees), 3 SSH key (signs).
// `place`: 1 Secure Enclave, `stored` is CryptoKit's encrypted handle; 2 software, `stored` is the private key itself.
// `context`: an LAContext that the person has already approved, or NULL. It is only borrowed.
// Each answers how many bytes it wrote to `out`, or below 0: -1 CryptoKit refused, -2 `out` is too small, -3 a wrong argument.
// Nothing is stored, logged or kept here. The caller wipes what is secret.
#pragma once
#include <stdint.h>

int32_t vulti_keys_enclave(void);                                       // 1 if this Mac has a Secure Enclave, else 0
int32_t vulti_keys_make(int32_t kind, int32_t place, uint8_t *out, int32_t room);   // a new key, as it is to be stored
int32_t vulti_keys_public(int32_t kind, int32_t place, const uint8_t *stored, int32_t stored_len, uint8_t *out, int32_t room);   // X9.63, 65 bytes
int32_t vulti_keys_sign(int32_t kind, int32_t place, const uint8_t *stored, int32_t stored_len, const void *context,
                        const uint8_t *message, int32_t message_len, uint8_t *out, int32_t room);        // ECDSA over SHA-256, DER
int32_t vulti_keys_agree(int32_t place, const uint8_t *stored, int32_t stored_len, const void *context,
                         const uint8_t *peer, int32_t peer_len, uint8_t *out, int32_t room);             // the quick key: 32 bytes, secret
