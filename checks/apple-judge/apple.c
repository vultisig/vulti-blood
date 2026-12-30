// STAND-IN for the parts of CoreFoundation and Security that ui_shell/judge.blood calls, on Linux: objects with counts, so that a leak, a use after the end
// or a call out of order is seen. It judges nothing: what it answers is told to it.
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
typedef struct O { int kind, refs; int64_t n; uint8_t *b; struct O *in[16]; } O;
enum { DATA = 1, TEXT, LIST, CERT, POLICY, TRUST };
static int live, wrong; static struct { int cert, policy, status, handed, yes, constant; } say;
static char seen[4096];
void stand_say(int cert, int policy, int status, int handed, int yes, int constant) { say.cert = cert; say.policy = policy; say.status = status; say.handed = handed; say.yes = yes; say.constant = constant; live = wrong = 0; seen[0] = 0; }
int stand_live(void) { return live; }
int stand_wrong(void) { return wrong; }
int64_t stand_seen(uint8_t *to, int64_t room) { int64_t n = strlen(seen); if (n > room) n = room; memcpy(to, seen, n); return n; }
static O *new(int kind) { O *o = calloc(1, sizeof *o); o->kind = kind; o->refs = 1; live++; return o; }
static O *is(O *o, int kind) { if (!o || o->refs < 1 || (kind && o->kind != kind)) { wrong++; return 0; } return o; }
static void note(const char *what, const uint8_t *b, int64_t n) { size_t at = strlen(seen); if (at + strlen(what) + n + 2 < sizeof seen) { strcpy(seen + at, what); at = strlen(seen); memcpy(seen + at, b, n); seen[at + n] = ' '; seen[at + n + 1] = 0; } }
static int64_t callbacks[8];
void *stand_find(int64_t where, const char *name) { (void)where; if (strcmp(name, "kCFTypeArrayCallBacks")) wrong++; return say.constant ? callbacks : 0; }
// Never freed, so that a use after the end is seen.
void CFRelease(O *o) { if (!is(o, 0)) return; if (--o->refs) return; live--; for (int i = 0; i < 16; i++) if (o->in[i]) CFRelease(o->in[i]); }
O *CFRetain(O *o) { if (is(o, 0)) o->refs++; return o; }
O *CFDataCreate(void *a, const uint8_t *b, int64_t n) { if (a) wrong++; O *o = new(DATA); o->b = malloc(n + 1); memcpy(o->b, b, n); o->n = n; return o; }
O *CFStringCreateWithBytes(void *a, const uint8_t *b, int64_t n, uint32_t how, uint8_t ext) { if (a || how != 0x08000100 || ext) wrong++; O *o = new(TEXT); o->b = malloc(n + 1); memcpy(o->b, b, n); o->n = n; return o; }
O *CFArrayCreateMutable(void *a, int64_t room, void *each) { if (a || room || each != callbacks) wrong++; return new(LIST); }
void CFArrayAppendValue(O *l, O *v) { if (is(l, LIST) && is(v, CERT)) l->in[l->n++] = CFRetain(v); }
O *SecCertificateCreateWithData(void *a, O *d) { if (a || !is(d, DATA)) { wrong++; return 0; } if (!say.cert || (d->n && d->b[0] == 'x')) return 0; O *o = new(CERT); o->in[0] = CFRetain(d); return o; }
O *SecPolicyCreateSSL(uint8_t server, O *host) { if (server != 1 || !is(host, TEXT)) wrong++; if (!say.policy) return 0; note("host=", host->b, host->n); O *o = new(POLICY); o->in[0] = CFRetain(host); return o; }
int32_t SecTrustCreateWithCertificates(O *certs, O *policy, O **out) {
    if (!is(certs, LIST) || !is(policy, POLICY) || !out) { wrong++; return -50; }
    for (int i = 0; i < certs->n; i++) note("cert=", certs->in[i]->in[0]->b, certs->in[i]->in[0]->n);
    if (say.handed) { O *t = new(TRUST); t->in[0] = CFRetain(certs); t->in[1] = CFRetain(policy); *out = t; }
    return say.status;
}
uint8_t SecTrustEvaluateWithError(O *t, void *error) { if (!is(t, TRUST) || error) wrong++; note("asked", 0, 0); return say.yes; }
