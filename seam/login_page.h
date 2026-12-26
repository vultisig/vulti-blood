/* The seam for vulti-core's `login_page` module.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness-login_page/src/seam_c.rs) and the Blood port
 * (blood/login_page). See PORTING.md, "The seam", for the common rules.
 *
 * Inputs: each is plain UTF-8, a pointer and a length, not terminated. An
 * optional input is empty for "none" (the Rust gives the same answer for
 * "none" and for an empty text in every one of them).
 *
 * Output: a tag byte, then text.
 *   0x00                 the operation's own "none", and nothing after it
 *   0x01 <UTF-8 text>    the address (ASCII, never empty)
 *
 * Return value: the number of bytes written to `out`, at least 1, or
 *   VB_NONE       an input is not UTF-8
 *   VB_TOO_SMALL  `out_cap` is too small; nothing was written
 * VB_NONE wins over VB_TOO_SMALL. A buffer of exactly the result's size
 * succeeds. 0 is never a result: a Blood export returns it on a trap.
 */
#ifndef VB_LOGIN_PAGE_H
#define VB_LOGIN_PAGE_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* login_page::normalize_login_url(address, site). */
int32_t vb_login_page_normalize(const uint8_t *address, size_t address_len,
                                const uint8_t *site, size_t site_len,
                                uint8_t *out, size_t out_cap);

/* login_page::open_url(host, login_url). `login_url` empty: none. */
int32_t vb_login_page_open(const uint8_t *host, size_t host_len,
                           const uint8_t *login_url, size_t login_url_len,
                           uint8_t *out, size_t out_cap);

/* login_page::of_proposal(entry), with the two fields it reads:
 * `login_url` (empty: none) and `host`.
 *
 * It compares registrable domains, which need the public suffix list. That
 * list is not ported, so the caller passes what these two of sites.rs
 * give, empty where they fail:
 *   `site`       sites::site_of_login(host)
 *   `page_site`  sites::normalize_host(the host of login_url); empty when
 *                login_url is not an address
 * The Blood port decides with these. The Rust reference runs Vulti's own
 * code, which looks both up itself: it only checks that they are UTF-8. */
int32_t vb_login_page_of_proposal(const uint8_t *login_url, size_t login_url_len,
                                  const uint8_t *host, size_t host_len,
                                  const uint8_t *site, size_t site_len,
                                  const uint8_t *page_site, size_t page_site_len,
                                  uint8_t *out, size_t out_cap);

#endif
