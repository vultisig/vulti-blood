/*
 * An addition to tailcat.h, by the tailcat in Blood alone (reports/net/relay-choice.md). An experiment.
 *
 * Starts a server on the relay that the Vulti app's own rules choose, so that the app only has to keep the region.
 */
#ifndef LIBTAILCAT_NEAREST_H
#define LIBTAILCAT_NEAREST_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * tc_server_new and tc_server_start in one, with the region chosen here.
 *
 * config: as for tc_server_new, with key and preshared_key, without region and region_id. derp_map_url is the relay map, an https
 * address; if there is none, tailcat's own map.
 *
 * derp_map, in config: for an app that reads the map itself. The library speaks TLS 1.3 alone, and the server of tailcat's own map does
 * not. With derp_map "" the map is not read here: if it is needed (nothing kept, or the kept relay is slow or does not start), the call
 * returns TC_OK, *out is 0, no server runs, and "why" is "map wanted". The app then reads region_map and calls again with the same
 * config and kept, and derp_map the JSON object that came, or {} if none did. With {} a kept region is used as it is, and without
 * one the relays of a copy in the library, if the map is tailcat's own; else the call fails.
 *
 * kept: what an earlier call told, as {"region": ..., "region_map": "...", "silent": ...} ("silent" may be missing); NULL or empty if nothing was kept. A region kept from
 * another map does not count.
 *
 * out: the server, a tc_server of tailcat.h, started; tc_close ends it.
 *
 * choice: JSON, to be freed with tc_free:
 *   {"region": {...}, "region_map": "https://...", "why": "kept", "kept_ms": 41, "near_ms": null, "built_in": false, "silent": null}
 *   why       "kept"       the region given. Nothing new to keep but "silent".
 *             "switched"   it takes more than 200 ms, and this one at least a third less; or it is dead: it did not answer at three
 *                          starts and for an hour, while others did
 *             "chosen"     nothing was kept, or it was of another map
 *             "fell back"  a server did not start on the kept one
 *             "map wanted" see derp_map; nothing runs and there is nothing to keep
 *             After "switched", "chosen" and "fell back" the app keeps region and region_map.
 *   built_in               true: no relay map came, and the relays are those of a copy in the library, of tailcat's own map alone. It is as old as
 *                          the library; the next start reads the map again.
 *   silent                 how long the kept relay has not answered, for the app to keep as it is and give back in kept; null: what was kept of
 *                          it is to go. An app that does not keep it stays on a dead relay for ever, as before.
 *   kept_ms, near_ms       what the kept and the nearest relay took to answer an HTTPS request on an open connection; null if not
 *                          measured, or without an answer.
 *
 * token: of tailcat.h, or 0. Without one it takes as long as the relays let it: up to 5 seconds without a sign from the map's
 * server and 4 without one from a relay, all relays at the same time. It blocks; do not call it on a thread that must not.
 *
 * As tc_server_start, it does not wait for the relay to let the server in.
 */
int32_t tc_server_start_nearest(char *config, const char *kept, uint64_t token, uint64_t *out, char **choice, char **error);

#ifdef __cplusplus
}
#endif

#endif
