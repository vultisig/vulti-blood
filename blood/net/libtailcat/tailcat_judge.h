/*
 * An addition to tailcat.h, by the tailcat in Blood alone (reports/net/ios-roots.md). An experiment.
 *
 * iOS does not tell an app which roots it trusts, only whether it trusts a chain. So there the app has to register a
 * judge, before it starts a client or a server; WITHOUT ONE EVERY RELAY IS REFUSED on iOS. Elsewhere the library reads the
 * system's roots itself, unless a judge is registered: then the judge decides there too.
 */
#ifndef LIBTAILCAT_JUDGE_H
#define LIBTAILCAT_JUDGE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Whether the system trusts this chain for a TLS server at `host`, now: 1 if it does. Anything else is a no.
 *
 * certificates[i] is lengths[i] bytes of DER, as the relay sent them, its own first; count is at least 1. host is a DNS name
 * or an IP address, NUL-terminated. All are gone when the call returns.
 *
 * Called once for each connection to a relay, on a thread of its own, after the relay has proved that it has the first
 * certificate's key and before anything but the first words of the handshake is sent to it; several calls may run at once. It may block. After 8 seconds its
 * answer counts no more, and the connection is refused.
 */
typedef int32_t (*tc_chain_judge)(const uint8_t *const *certificates, const size_t *lengths, size_t count, const char *host);

/* Registers the judge for all connections from now on, or with NULL none. The function has to stay for good. Returns 0. */
int32_t tc_set_chain_judge(tc_chain_judge judge);

#ifdef __cplusplus
}
#endif

#endif
