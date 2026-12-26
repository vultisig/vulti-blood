/* A Linux stand-in for the part of Apple's dns_sd that blood/net/nearby_apple calls, for one program alone: what it registers, it finds. Written
   for the test from the header's text; nothing of Apple's. A question's socket is a pipe with a byte for each thing it has to say, and
   it calls back only inside DNSServiceProcessResult, as Apple's does. The addresses are 127.0.0.1 and fe80::1 on network 7. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
typedef struct say { struct say *next; int add; char name[64]; uint32_t on; } say;
typedef struct ref { struct ref *next; int kind, rd, wr; void *f, *word; say *first; char name[64], type[64], host[64]; uint16_t port, txt_len; unsigned char txt[256]; uint32_t on, asked; } ref;
enum { REGISTER, BROWSE, RESOLVE, LOOKUP };
static ref *all;
static void tell(ref *r, int add, const char *name, uint32_t on) {
    say *s = calloc(1, sizeof *s), **p = &r->first;
    s->add = add; s->on = on; snprintf(s->name, sizeof s->name, "%s", name);
    while (*p) p = &(*p)->next;
    *p = s; if (write(r->wr, "x", 1) != 1) abort();
}
static ref *make(ref **out, int kind, void *f, void *word) {
    int p[2]; if (pipe(p)) abort();
    ref *r = calloc(1, sizeof *r); r->kind = kind; r->rd = p[0]; r->wr = p[1]; r->f = f; r->word = word; r->next = all; all = r; *out = r; return r;
}
static ref *named(const char *name, const char *type) {
    for (ref *r = all; r; r = r->next) if (r->kind == REGISTER && !strcmp(r->name, name) && !strcmp(r->type, type)) return r;
    return 0;
}
int32_t DNSServiceRegister(ref **out, uint32_t flags, uint32_t on, const char *name, const char *type, const char *domain, const char *host, uint16_t port, uint16_t txt_len, const void *txt, void *f, void *word) {
    if (flags || on || domain || host || txt_len > 255 || !*name) return -65540;
    if (strcmp(type, "_denied._tcp") == 0) return -65570;
    char n[64]; snprintf(n, sizeof n, "%s", name);
    for (int i = 2; named(n, type); i++) snprintf(n, sizeof n, "%.50s (%d)", name, i);
    ref *r = make(out, REGISTER, f, word);
    strcpy(r->name, n); snprintf(r->type, sizeof r->type, "%s", type); r->port = port; r->txt_len = txt_len; memcpy(r->txt, txt, txt_len);
    tell(r, 1, n, 0);
    for (ref *b = all; b; b = b->next) if (b->kind == BROWSE && !strcmp(b->type, type)) tell(b, 1, n, 7);
    return 0;
}
int32_t DNSServiceBrowse(ref **out, uint32_t flags, uint32_t on, const char *type, const char *domain, void *f, void *word) {
    if (flags || on || strcmp(domain, "local.")) return -65540;
    ref *r = make(out, BROWSE, f, word); snprintf(r->type, sizeof r->type, "%s", type);
    for (ref *b = all; b; b = b->next) if (b->kind == REGISTER && !strcmp(b->type, type)) tell(r, 1, b->name, 7);
    return 0;
}
int32_t DNSServiceResolve(ref **out, uint32_t flags, uint32_t on, const char *name, const char *type, const char *domain, void *f, void *word) {
    if (flags || on != 7 || strcmp(domain, "local.")) return -65540;
    ref *r = make(out, RESOLVE, f, word); snprintf(r->name, sizeof r->name, "%s", name); snprintf(r->type, sizeof r->type, "%s", type);
    tell(r, 1, name, on); return 0;
}
int32_t DNSServiceGetAddrInfo(ref **out, uint32_t flags, uint32_t on, uint32_t kinds, const char *host, void *f, void *word) {
    if (flags || on != 7 || kinds != 3 || strcmp(host, "stand-in.local.")) return -65540;
    ref *r = make(out, LOOKUP, f, word); tell(r, 4, "", on); tell(r, 6, "", on); return 0;
}
int DNSServiceRefSockFD(ref *r) { return r->rd; }
int32_t DNSServiceProcessResult(ref *r) {
    char c; if (read(r->rd, &c, 1) != 1) return -65563;
    say *s = r->first; r->first = s->next;
    if (r->kind == REGISTER) ((void (*)(ref *, uint32_t, int32_t, const char *, const char *, const char *, void *))r->f)(r, 2, 0, s->name, r->type, "local.", r->word);
    if (r->kind == BROWSE) ((void (*)(ref *, uint32_t, uint32_t, int32_t, const char *, const char *, const char *, void *))r->f)(r, s->add ? 2 : 0, s->on, 0, s->name, r->type, "local.", r->word);
    if (r->kind == RESOLVE) {
        ref *a = named(s->name, r->type);
        if (a) ((void (*)(ref *, uint32_t, uint32_t, int32_t, const char *, const char *, uint16_t, uint16_t, const unsigned char *, void *))r->f)(r, 0, s->on, 0, "full", "stand-in.local.", a->port, a->txt_len, a->txt, r->word);
    }
    if (r->kind == LOOKUP) {
        unsigned char v4[16] = { 16, 2, 0, 0, 127, 0, 0, 1 }, v6[28] = { 28, 30, 0, 0, 0, 0, 0, 0, 0xFE, 0x80 };
        v6[23] = 1; v6[24] = 7;
        ((void (*)(ref *, uint32_t, uint32_t, int32_t, const char *, const void *, uint32_t, void *))r->f)(r, 2, s->on, 0, "stand-in.local.", s->add == 4 ? v4 : v6, 120, r->word);
    }
    free(s); return 0;
}
void DNSServiceRefDeallocate(ref *r) {
    ref **p = &all; while (*p != r) p = &(*p)->next;
    *p = r->next;
    if (r->kind == REGISTER) for (ref *b = all; b; b = b->next) if (b->kind == BROWSE && !strcmp(b->type, r->type)) tell(b, 0, r->name, 7);
    while (r->first) { say *s = r->first; r->first = s->next; free(s); }
    close(r->rd); close(r->wr); memset(r, 0x5A, sizeof *r); free(r);
}
