/* The seam for the Public Suffix List as vulti-core asks it (psl::domain_str,
 * psl 2.1.265). Rules common to every seam: PORTING.md. */
#ifndef VB_PSL_H
#define VB_PSL_H

#include <stddef.h>
#include <stdint.h>

#ifndef VB_NONE
#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)
#endif

/* The registrable domain of `name`, a host name as sites.rs has it by then: lowercase
 * ASCII letters, digits and hyphens, dots between, no label empty. VB_NONE:
 * the name is a public suffix itself. No secret. */
int32_t vb_psl_domain(const uint8_t *name, size_t name_len, uint8_t *out, size_t out_cap);

#endif
