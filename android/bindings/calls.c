/* The calls that are not one to one between UniFFI and the Blood core, by hand: what a call's parameters are made of, and the app's own two
 * objects, which are asked between a call's halves. As mac/swift/App/Core.swift has them for the Mac, held against vulti-ffi's lib.rs.
 * EXPERIMENT. Nothing ships; no cryptographer has read any of it. */
#include "vu.h"
#include "gen.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define OBJ(h) ((Obj *)(uintptr_t)(h))
static const Buf NOTHING;

/* ------------------------------------------------------------- small help */

static uint32_t le32(const uint8_t *p) { uint32_t v; memcpy(&v, p, 4); return v; }
static uint64_t le64(const uint8_t *p) { uint64_t v; memcpy(&v, p, 8); return v; }
static Slice str(Buf b) { return (Slice){b.data, b.len}; }
/* A top level ByteArray: its length, big-endian, then it. */
static int bytes(Buf b, Slice *s) {
    if (b.len < 4 || __builtin_bswap32(le32(b.data)) != b.len - 4) return 0;
    *s = (Slice){b.data + 4, b.len - 4}; return 1;
}
/* What Blood gave as `bytes` or `string`: the length in front, little-endian. */
static Slice inner(Buf b) { return b.len < 4 || le32(b.data) != b.len - 4 ? (Slice){0, 0} : (Slice){b.data + 4, b.len - 4}; }

/* A frame for Blood, made here. */
static void add(Buf *b, const void *p, size_t n) {
    if (b->capacity - b->len < n) { Buf c = buf_new((b->capacity + n) * 2); memcpy(c.data, b->data, b->len); c.len = b->len; buf_free(*b); *b = c; }
    if (n) memcpy(b->data + b->len, p, n);
    b->len += n;
}
static void add8(Buf *b, uint8_t v) { add(b, &v, 1); }
static void add32(Buf *b, uint32_t v) { add(b, &v, 4); }
static void add_text(Buf *b, const uint8_t *p, size_t n) { add32(b, (uint32_t)n); add(b, p, n); }

/* The place after a value of `type` in a frame that to_blood has made: its lengths have been held against its end. */
static const uint8_t *after(const uint8_t *p, uint16_t type) {
    const Ty *t = &TY[type]; uint32_t n;
    switch (t->k) {
    case T_BOOL: case T_U8: case T_ENUM: return p + 1;
    case T_U32: case T_F32: return p + 4;
    case T_U64: case T_F64: return p + 8;
    case T_STR: case T_BYTES: return p + 4 + le32(p);
    case T_LIST: for (n = le32(p), p += 4; n--;) p = after(p, t->a); return p;
    case T_MAP: for (n = le32(p), p += 4; n--;) p = after(after(p, t->a), t->b); return p;
    case T_OPT: return *p ? after(p + 1, t->a) : p + 1;
    case T_REC: for (uint16_t k = 0; k < t->b; k++) p = after(p, FIELDS[t->a + k]); return p;
    case T_VAR: for (uint16_t c = 0; c < t->b; c++) if (CASES[t->a + c].tag == *p) { p++; for (uint16_t k = 0; k < CASES[t->a + c].n; k++) p = after(p, FIELDS[CASES[t->a + c].from + k]); return p; } abort();
    default: abort();
    }
}
/* Where each field of a record begins; gives the place after it. */
static const uint8_t *places(const uint8_t *p, uint16_t type, const uint8_t **at) {
    const Ty *t = &TY[type];
    for (uint16_t k = 0; k < t->b; k++) { at[k] = p; p = after(p, FIELDS[t->a + k]); }
    return at[t->b] = p;
}
#define SPAN(b, at, i, j) add(b, (at)[i], (size_t)((at)[j] - (at)[i]))   /* fields i to j - 1 as they are */

/* A call whose answer is needed after another one, or after the app was asked: copied out. 1 when there is one. */
static int go(Fn *f, const Slice *s, uint64_t *x, int nobjs, Obj *const *objs, const uint8_t *at, Buf *answer, Status *st) {
    const uint8_t *p; size_t n; uint64_t none[1]; *answer = NOTHING;
    int r = invoke(f, s, x ? x : none, objs, at, nobjs, &p, &n, st);
    if (r == R_NONE) panic(st, f->name, "no answer");
    if (r != R_OK) return 0;
    *answer = buf_new(n); memcpy(answer->data, p, n); answer->len = n; done(n + (f->throws ? 1 : 0));
    return 1;
}
/* The same for a call with at most one object, its first number. */
static int go1(Fn *f, const Slice *s, uint64_t *x, uint64_t object, Buf *answer, Status *st) {
    static const uint8_t first[] = {0}; uint64_t own[8] = {0}; Obj *o = OBJ(object);
    return go(f, s, x ? x : own, object ? 1 : 0, &o, first, answer, st);
}
/* The answer for Kotlin. */
static Buf give(Fn *f, Buf answer, uint16_t type, Status *st) {
    Buf b = NOTHING;
    if (!to_uniffi(answer.data, answer.len, type, &b)) panic(st, f->name, "an answer that does not read");
    buf_free(answer); return b;
}
static uint64_t give_object(Fn *f, Buf answer, uint16_t kind, Status *st) {
    uint64_t h = 0;
    if (answer.len == 8) h = obj_new(le64(answer.data), kind); else panic(st, f->name, "an answer that does not read");
    buf_free(answer); return h;
}
static int unread(Status *st, const char *name) { panic(st, name, "an argument that does not read"); return 0; }

/* --------------------------------------------------- the app's own objects */

EXPORT void uniffi_vulti_ffi_fn_init_callback_vtable_devicekeyprovider(const KeyTable *t) { KEYS = *t; }
EXPORT void uniffi_vulti_ffi_fn_init_callback_vtable_identitykeyprovider(const IdentityTable *t) { IDENTITIES = *t; }

/* lib.rs, VultiError's texts, of an error as Kotlin writes it (big-endian: its number, its fields). */
static void text_of(const Buf *e, Buf *out) {
    static const char *const SAYS[] = {"", "malformed data: ", "not enough devices", "", "device key: ", "unknown device", "handshake failed",
                                       "share is from an old epoch", "not found", "this code needs a second device", ""};
    uint32_t c = e->len >= 4 ? __builtin_bswap32(le32(e->data)) : 0; const uint8_t *p = e->data + 4;
    if (c < 1 || c > 10) return;
    if (c == 3 && e->len >= 9) { char a[40]; add(out, a, (size_t)snprintf(a, sizeof a, "device %u sent invalid data: ", *p++)); }
    add(out, SAYS[c], strlen(SAYS[c]));
    if ((c == 1 || c == 3 || c == 4 || c == 10) && (size_t)(e->data + e->len - p) >= 4) {
        uint32_t n = __builtin_bswap32(le32(p));
        if (n <= (size_t)(e->data + e->len - p) - 4) add(out, p + 4, n);
    }
}
/* An answer of the app's: 1 and what it is in `out`, or 0 and the text the Rust makes of the refusal (`Adapter`, `IdentityAdapter`). */
static int answered(Buf got, Status *said, Buf *out, Buf *why) {
    Slice s;
    if (said->code == 0) {
        if (bytes(got, &s)) { *out = buf_new(s.n); memcpy(out->data, s.p, s.n); out->len = s.n; buf_free(got); return 1; }
        buf_free(got); *why = buf_new(32); add(why, "device key: ", 12); return 0;
    }
    *why = buf_new(64);
    if (said->code == 1) text_of(&said->err, why);
    else { add(why, "device key: ", 12); add(why, said->err.data, said->err.len); }    /* From<UnexpectedUniFFICallbackError> */
    buf_free(said->err); return 0;
}
/* A top level ByteArray for Kotlin, which frees it. */
static Buf outward(Slice s) { Buf b = buf_new(s.n + 4); uint32_t n = __builtin_bswap32((uint32_t)s.n); add(&b, &n, 4); add(&b, s.p, s.n); return b; }
static int ecdh(uint64_t key, Slice point, Buf *out, Buf *why) {
    Status said = {0, NOTHING}; Buf got = NOTHING; KEYS.ecdh(key, outward(point), &got, &said); return answered(got, &said, out, why);
}
static int public_key(uint64_t id, Buf *out, Buf *why) { Status said = {0, NOTHING}; Buf got = NOTHING; IDENTITIES.public_key(id, &got, &said); return answered(got, &said, out, why); }
static int pq_seed(uint64_t id, Buf *out, Buf *why) { Status said = {0, NOTHING}; Buf got = NOTHING; IDENTITIES.pq_seed(id, &got, &said); return answered(got, &said, out, why); }
static int sign(uint64_t id, Slice m, Buf *out, Buf *why) { Status said = {0, NOTHING}; Buf got = NOTHING; IDENTITIES.sign(id, outward(m), &got, &said); return answered(got, &said, out, why); }

/* VultiError::DeviceKey with that text. Takes `why`. */
static int refused(Status *st, Buf why) {
    uint32_t c = __builtin_bswap32(4), n = __builtin_bswap32((uint32_t)why.len);
    if (st->err.data) buf_free(st->err);
    st->code = 1; st->err = buf_new(why.len + 8); add(&st->err, &c, 4); add(&st->err, &n, 4); add(&st->err, why.data, why.len);
    buf_free(why); return 0;
}

/* What the device's key says to the points of a `_begin`, one after the other till it refuses: KeyAnswers. The `_finish` is called
 * also then, and does with the store or the memo what the core does. */
typedef struct { Buf frame, why; uint32_t whole; } Asked;    /* whole: answers of 32 bytes */
static Asked ask_telling(uint64_t key, Buf points, atomic_uint *had_now) {
    Asked a = {buf_new(points.len + 16), NOTHING, 0}; uint32_t n = points.len >= 4 ? le32(points.data) : 0, had = 0; const uint8_t *p = points.data + 4, *end = points.data + points.len;
    add32(&a.frame, 0);
    for (uint32_t i = 0; i < n && !a.why.data && end - p >= 4 && (size_t)(end - p) - 4 >= le32(p); i++) {
        Buf shared; Slice point = {p + 4, le32(p)}; p += 4 + point.n;
        if (ecdh(key, point, &shared, &a.why)) { 
            /* One that is not 32 bytes ends it, as in the Rust: the `_finish` says so, and the person is not asked again. */
            int whole = shared.len == 32; add_text(&a.frame, shared.data, shared.len); had++; buf_free(shared);
            if (!whole) break;
            a.whole++;
            if (had_now) atomic_fetch_add(had_now, 1);
        }
    }
    memcpy(a.frame.data, &had, 4);
    add8(&a.frame, a.why.data != 0);
    if (a.why.data) { int k = a.why.len >= 12 && !memcmp(a.why.data, "device key: ", 12) ? 12 : 0; add_text(&a.frame, a.why.data + k, a.why.len - (size_t)k); }
    buf_free(points); return a;
}
static Asked ask(uint64_t key, Buf points) { return ask_telling(key, points, 0); }
/* The key's own words, for an error that is about it. */
static void asked_done(Asked a, Status *st) {
    buf_free(a.frame);
    if (!a.why.data) return;
    if (st->code == 1 && st->err.len >= 4 && __builtin_bswap32(le32(st->err.data)) == 4) refused(st, a.why); else buf_free(a.why);
}

/* ---------------------------------------- parameters made of parts of others */

/* HealthEntry of Entry: no notes, keys, files or earlier passwords, only whether there is one. The fields by their place in Entry. */
enum { E_ID, E_HOST, E_USERNAME, E_PASSWORD, E_NOTES, E_QUICK, E_CREATED, E_UPDATED, E_DELETED, E_FILE, E_TOTP, E_PASSKEY, E_EDIT_OF, E_HISTORY, E_ITEM,
       E_LOGIN_URL, E_OWNER_CODE, E_RETIRED, E_SECOND, E_KEEPS, E_FIELDS = 25 };
_Static_assert(E_KEEPS == 19, "Entry's fields");
static int health(Buf entries, Buf *out) {
    Slice s; const uint8_t *at[E_FIELDS + 1];
    if (!to_blood(&entries, TY_SequenceTypeEntry, &s)) return 0;
    if (TY[TY_TypeEntry].b != E_FIELDS) abort();
    uint32_t n = le32(s.p); const uint8_t *p = s.p + 4;
    *out = buf_new(s.n + 64); add32(out, n);
    while (n--) {
        p = places(p, TY_TypeEntry, at);
        SPAN(out, at, E_ID, E_NOTES); SPAN(out, at, E_CREATED, E_FILE); SPAN(out, at, E_RETIRED, E_SECOND);
        add8(out, *at[E_FILE]); add8(out, *at[E_TOTP] || *at[E_OWNER_CODE]); add8(out, *at[E_SECOND]);
        const uint8_t *h = at[E_HISTORY]; int had = le32(h) > 0; add8(out, (uint8_t)had);
        if (had) { h += 4; h += 4 + le32(h); add(out, h, 8); }
    }
    return 1;
}

EXPORT Buf uniffi_vulti_ffi_fn_func_password_health(Buf entries, uint64_t now, Buf ranges, Buf usage, Status *st) {
    Buf e = NOTHING, u = buf_new(usage.len + 8), got = NOTHING; Slice s[3], us; uint64_t x[] = {now};
    if (!health(entries, &e) || !to_blood(&ranges, TY_MapStringString, &s[1]) || !to_blood(&usage, TY_SequenceTypeUsageRecord, &us)) unread(st, "password_health");
    else {
        uint32_t n = le32(us.p); const uint8_t *p = us.p + 4; add32(&u, n);
        while (n--) { p++; add(&u, p, 4 + le32(p)); p += 4 + le32(p); }    /* the notes, without the device */
        s[0] = str(e); s[2] = str(u);
        if (go(&B_password_health, s, x, 0, 0, 0, &got, st)) got = give(&B_password_health, got, TY_TypePasswordHealth, st);
    }
    buf_free(entries); buf_free(ranges); buf_free(usage); buf_free(e); buf_free(u); return got;
}
EXPORT Buf uniffi_vulti_ffi_fn_func_breach_prefixes(Buf entries, Status *st) {
    Buf e = NOTHING, got = NOTHING;
    if (!health(entries, &e)) unread(st, "breach_prefixes");
    else { Slice s = str(e); if (go(&B_breach_prefixes, &s, 0, 0, 0, 0, &got, st)) got = give(&B_breach_prefixes, got, TY_SequenceString, st); }
    buf_free(entries); buf_free(e); return got;
}

/* Blood has no clock here: the time goes over, whole seconds since 1970 as the core reads them. */
EXPORT Buf uniffi_vulti_ffi_fn_func_id_from_text(Buf lines, Status *st) {
    static const Call c = {&B_id_from_text, 2, {{P_FRAME, TY_SequenceString}, {P_NUM, 0}}, G_OPT, TY_TypeItem};
    time_t t = time(0); Arg a[] = {{.b = lines}, {.x = t > 0 ? (uint64_t)t : 0}};
    return call(&c, a, st).b;
}

/* Of what was found only what is looked at goes over. */
EXPORT void uniffi_vulti_ffi_fn_method_activitybox_record(uint64_t box, uint64_t vault, Buf kind, Buf site, Buf name, Buf found, uint64_t now, Status *st) {
    static const uint8_t at[] = {0, 1}; Obj *o[] = {OBJ(box), OBJ(vault)}; uint64_t x[3] = {0, 0, now}; Buf f = buf_new(found.len + 8), got = NOTHING; Slice s[4], fs;
    if (!to_blood(&found, TY_SequenceTypeFoundLogin, &fs)) unread(st, "activity_box_record");
    else {
        uint32_t n = le32(fs.p); const uint8_t *p = fs.p + 4, *w[16]; add32(&f, n);
        while (n--) { p = places(p, TY_TypeFoundLogin, w); SPAN(&f, w, 0, 3); }
        s[0] = str(kind); s[1] = str(site); s[2] = str(name); s[3] = str(f);
        go(&B_activity_box_record, s, x, 2, o, at, &got, st);
    }
    buf_free(got); buf_free(f); buf_free(kind); buf_free(site); buf_free(name); buf_free(found); obj_drop(box); obj_drop(vault);
}

/* An object that may be missing: Blood has 0 for none. */
static int maybe(Buf b, uint64_t *h) {
    *h = 0;
    if (b.len == 1 && !b.data[0]) return 1;
    if (b.len != 9 || b.data[0] != 1) return 0;
    *h = __builtin_bswap64(le64(b.data + 1)); return 1;
}
static Buf index_call(Fn *f, uint64_t index, Buf only, const Slice *s, uint16_t type, Status *st) {
    static const uint8_t at[] = {0, 1}; uint64_t pick, x[2] = {0, 0}; Buf got = NOTHING;
    if (!maybe(only, &pick)) unread(st, f->name);
    else { Obj *o[] = {OBJ(index), OBJ(pick)}; if (go(f, s, x, 2, o, at, &got, st)) got = give(f, got, type, st); }
    if (pick) obj_drop(pick);
    buf_free(only); obj_drop(index); return got;
}
EXPORT Buf uniffi_vulti_ffi_fn_method_entryindex_factors(uint64_t index, Buf only, Status *st) { return index_call(&B_entry_index_factors, index, only, 0, TY_SequenceTypeIndexFactorChoice, st); }
EXPORT Buf uniffi_vulti_ffi_fn_method_entryindex_view(uint64_t index, Buf ask_, Buf only, Status *st) {
    Slice s; Buf got = NOTHING;
    if (to_blood(&ask_, TY_TypeIndexAsk, &s)) got = index_call(&B_entry_index_view, index, only, &s, TY_TypeIndexView, st);
    else { unread(st, "entry_index_view"); buf_free(only); obj_drop(index); }
    buf_free(ask_); return got;
}

/* Only what decides goes over: no notes, no name. */
enum { S_PASSWORD = 3, S_KEEPS = 7, S_SAVED = 8, S_FIELDS = 15 };
EXPORT Buf uniffi_vulti_ffi_fn_func_pending_password(Buf save, Buf current, Status *st) {
    Slice a, b, s[3]; const uint8_t *p[S_FIELDS + 1], *q[E_FIELDS + 1]; Buf got = NOTHING;
    if (TY[TY_TypePendingSave].b != S_FIELDS || TY[TY_TypeEntry].b != E_FIELDS) abort();
    if (!to_blood(&save, TY_TypePendingSave, &a) || !to_blood(&current, TY_TypeEntry, &b)) unread(st, "pending_password");
    else {
        places(a.p, TY_TypePendingSave, p); places(b.p, TY_TypeEntry, q);
        uint64_t x[] = {*p[S_KEEPS], le64(p[S_SAVED])};
        s[0] = (Slice){p[S_PASSWORD] + 4, le32(p[S_PASSWORD])}; s[1] = (Slice){q[E_PASSWORD] + 4, le32(q[E_PASSWORD])};
        s[2] = (Slice){q[E_HISTORY], (size_t)(q[E_HISTORY + 1] - q[E_HISTORY])};
        if (go(&B_pending_password, s, x, 0, 0, 0, &got, st)) got = give(&B_pending_password, got, TY_TypePendingPassword, st);
    }
    buf_free(save); buf_free(current); return got;
}
EXPORT Buf uniffi_vulti_ffi_fn_func_usage_line(Buf usage, Buf devices, Status *st) {
    Slice u, d, s[2]; const uint8_t *p[6], *q[5]; Buf names = buf_new(devices.len + 8), got = NOTHING; const uint8_t *a; size_t n;
    if (!to_blood(&usage, TY_TypeEntryUsage, &u) || !to_blood(&devices, TY_SequenceTypeDeviceSeen, &d)) unread(st, "usage_line");
    else {
        if (places(u.p, TY_TypeEntryUsage, p) != p[5]) abort();
        uint32_t k = le32(d.p); const uint8_t *r = d.p + 4; add32(&names, k);
        while (k--) { r = places(r, TY_TypeDeviceSeen, q); SPAN(&names, q, 0, 2); }
        uint64_t x[] = {le32(p[0])}; s[0] = (Slice){p[4], (size_t)(p[5] - p[4])}; s[1] = str(names);
        int r1 = invoke(&B_usage_line, s, x, 0, 0, 0, &a, &n, st);
        if (r1 == R_NONE) { got = buf_new(1); add8(&got, 0); }
        if (r1 == R_OK) { Slice t = {a + 4, n - 4}; Buf w = outward(t); got = buf_new(n + 1); add8(&got, 1); add(&got, w.data, w.len); buf_free(w); done(n); }
    }
    buf_free(usage); buf_free(devices); buf_free(names); return got;
}

/* ------------------------------------------ the device's key between two halves */

/* What is sealed to the device: the point of it, what the key makes of that, and the rest. */
static int sealed_open(Fn *begin, Fn *finish, uint64_t key, Buf own, Buf sealed, Buf *got, Status *st) {
    Slice s[3]; Buf point = NOTHING, shared = NOTHING, why; int ok = 0; *got = NOTHING;
    if (!bytes(own, &s[0]) || !bytes(sealed, &s[1])) unread(st, begin->name);
    else if (go(begin, s, 0, 0, 0, 0, &point, st)) {
        if (!ecdh(key, inner(point), &shared, &why)) refused(st, why);
        else { s[2] = str(shared); ok = go(finish, s, 0, 0, 0, 0, got, st); }
    }
    buf_free(point); buf_free(shared); buf_free(own); buf_free(sealed); KEYS.drop(key); return ok;
}
#define SEALED(name, type) \
    EXPORT Buf uniffi_vulti_ffi_fn_func_##name(uint64_t key, Buf own, Buf sealed, Status *st) { \
        Buf got; return sealed_open(&B_##name##_begin, &B_##name##_finish, key, own, sealed, &got, st) ? give(&B_##name##_finish, got, type, st) : NOTHING; }
SEALED(open_enroll_part, TY_ByteArray)
SEALED(open_share_package, TY_TypeSharePackage)
SEALED(open_device_package, TY_TypeDevicePackage)
SEALED(open_unsynced_note, TY_TypeUnsyncedNote)
SEALED(open_login_grant, TY_TypeLoginGrant)
EXPORT uint64_t uniffi_vulti_ffi_fn_func_ssh_open_share(uint64_t key, Buf own, Buf sealed, Status *st) {
    Buf got; return sealed_open(&B_ssh_open_share_begin, &B_ssh_open_share_finish, key, own, sealed, &got, st) ? give_object(&B_ssh_open_share_finish, got, KIND_SshShare, st) : 0;
}

EXPORT uint64_t uniffi_vulti_ffi_fn_constructor_vaultslot_decoy(uint64_t key, Status *st) {
    Buf got; uint64_t h = 0;
    if (go(&B_vault_slot_decoy_begin, 0, 0, 0, 0, 0, &got, st)) {
        Asked a = ask(key, got); Slice s = str(a.frame);
        if (go(&B_vault_slot_decoy_finish, &s, 0, 0, 0, 0, &got, st)) h = give_object(&B_vault_slot_decoy_finish, got, KIND_VaultSlot, st);
        asked_done(a, st);
    }
    KEYS.drop(key); return h;
}
EXPORT uint64_t uniffi_vulti_ffi_fn_constructor_vaultslot_derive(uint64_t key, Buf name, Status *st) {
    Slice s[2] = {str(name)}; Buf got; uint64_t h = 0;
    if (go(&B_vault_slot_derive_begin, s, 0, 0, 0, 0, &got, st)) {
        Asked a = ask(key, got); s[1] = str(a.frame);
        if (go(&B_vault_slot_derive_finish, s, 0, 0, 0, 0, &got, st)) h = give_object(&B_vault_slot_derive_finish, got, KIND_VaultSlot, st);
        asked_done(a, st);
    }
    buf_free(name); KEYS.drop(key); return h;
}

/* Looks in the store: `text` decides the points, `more` goes to the second half alone. */
static Buf look(Fn *begin, Fn *finish, uint64_t store, uint64_t key, Buf text, const Slice *more, uint16_t type, Status *st) {
    Slice s[3] = {str(text)}; Buf got;
    if (go(begin, s, 0, 0, 0, 0, &got, st)) {
        Asked a = ask(key, got); int k = 1; if (more) s[k++] = *more; s[k] = str(a.frame);
        if (go1(finish, s, 0, store, &got, st)) got = give(finish, got, type, st);
        asked_done(a, st);
    }
    buf_free(text); KEYS.drop(key); obj_drop(store); return got;
}
EXPORT Buf uniffi_vulti_ffi_fn_method_quickstore_get(uint64_t q, uint64_t key, Buf host, Status *st) { return look(&B_quick_store_get_begin, &B_quick_store_get_finish, q, key, host, 0, TY_SequenceTypeCredential, st); }
EXPORT Buf uniffi_vulti_ffi_fn_method_quickstore_find(uint64_t q, uint64_t key, Buf query, Status *st) { return look(&B_quick_store_find_begin, &B_quick_store_find_finish, q, key, query, 0, TY_SequenceTypeFoundLogin, st); }
EXPORT Buf uniffi_vulti_ffi_fn_method_quickstore_find_with_files(uint64_t q, uint64_t key, Buf query, Status *st) {
    return look(&B_quick_store_find_with_files_begin, &B_quick_store_find_with_files_finish, q, key, query, 0, TY_SequenceTypeFoundLogin, st);
}
EXPORT Buf uniffi_vulti_ffi_fn_method_quickstore_passkeys(uint64_t q, uint64_t key, Buf rp, Buf allow, Status *st) {
    Slice s; Buf got = NOTHING;
    if (to_blood(&allow, TY_SequenceByteArray, &s)) got = look(&B_quick_store_passkeys_begin, &B_quick_store_passkeys_finish, q, key, rp, &s, TY_SequenceTypePasskey, st);
    else { unread(st, "quick_store_passkeys"); buf_free(rp); KEYS.drop(key); obj_drop(q); }
    buf_free(allow); return got;
}

EXPORT void uniffi_vulti_ffi_fn_method_quickstore_put(uint64_t q, uint64_t key, Buf host, Buf credentials, Status *st) {
    Slice s; Buf got = NOTHING;
    if (to_blood(&credentials, TY_SequenceTypeCredential, &s)) got = look(&B_quick_store_put_begin, &B_quick_store_put_finish, q, key, host, &s, TY_Boolean, st);
    else { unread(st, "quick_store_put"); buf_free(host); KEYS.drop(key); obj_drop(q); }
    buf_free(got); buf_free(credentials);
}

/* A save or a rebuild between its halves is an object of Blood's; the key is asked while nothing is lent: a person may take their time.
 * `also`: what the second half changes beside it. */
static int halves(Fn *points, Fn *finish, uint64_t key, Buf begun, uint64_t also, uint64_t memo, Buf *got, Status *st) {
    static const uint8_t at[] = {0, 1}; uint64_t half = give_object(points, begun, 0, st); Buf p; int ok = 0; *got = NOTHING;
    if (!half) return 0;
    if (go1(points, 0, 0, half, &p, st)) {
        /* The Rust's memo has each answer as it comes, and the app shows by its count how far a rebuild is. Blood's has them at the end. */
        atomic_uint *coming = memo ? &OBJ(memo)->coming : 0;
        Asked a = ask_telling(key, p, coming); Slice s = str(a.frame); uint64_t x[2]; Obj *o[] = {OBJ(half), OBJ(also)};
        ok = go(finish, &s, x, also ? 2 : 1, o, at, got, st);
        if (coming) atomic_fetch_sub(coming, a.whole);
        asked_done(a, st);
    }
    obj_drop(half); return ok;
}
static void save(Fn *begin, uint64_t store, uint64_t key, const Slice *s, Status *st) {
    Buf got;
    if (go1(begin, s, 0, store, &got, st)) { halves(&B_quick_save_points, &B_quick_save_finish, key, got, store, 0, &got, st); buf_free(got); }
}
EXPORT void uniffi_vulti_ffi_fn_method_quickstore_upsert(uint64_t q, uint64_t key, Buf host, Buf credential, Status *st) {
    Slice s[2] = {str(host)};
    if (to_blood(&credential, TY_TypeCredential, &s[1])) save(&B_quick_store_upsert_begin, q, key, s, st); else unread(st, "quick_store_upsert");
    buf_free(host); buf_free(credential); KEYS.drop(key); obj_drop(q);
}
EXPORT void uniffi_vulti_ffi_fn_method_quickstore_upsert_edit(uint64_t q, uint64_t key, Buf host, Buf was, Buf credential, Status *st) {
    Slice s[3] = {str(host), str(was)};
    if (to_blood(&credential, TY_TypeCredential, &s[2])) save(&B_quick_store_upsert_edit_begin, q, key, s, st); else unread(st, "quick_store_upsert_edit");
    buf_free(host); buf_free(was); buf_free(credential); KEYS.drop(key); obj_drop(q);
}
EXPORT uint64_t uniffi_vulti_ffi_fn_method_quickkeymemo_count(uint64_t memo, Status *st) {
    static const Call c = {&B_quick_key_memo_count, 1, {{P_OBJ, 0}}, G_NUM, 0};
    uint64_t more = atomic_load(&OBJ(memo)->coming); Arg a[] = {{.x = memo}}; return call(&c, a, st).x + more;
}
static uint64_t rebuilt(Fn *begin, uint64_t key, uint64_t memo, const Slice *s, uint32_t decoys, Status *st) {
    static const uint8_t first[] = {0}; Obj *o = OBJ(memo); uint64_t x[2] = {decoys, decoys}, h = 0; Buf got;
    if (go(begin, s, x, memo ? 1 : 0, &o, first, &got, st) && halves(&B_quick_rebuild_points, &B_quick_rebuild_finish, key, got, memo, memo, &got, st))
        h = give_object(&B_quick_rebuild_finish, got, KIND_QuickStore, st);
    return h;
}
EXPORT uint64_t uniffi_vulti_ffi_fn_constructor_quickstore_rebuild(uint64_t key, Buf entries, uint32_t decoys, Status *st) {
    Slice s; uint64_t h = 0;
    if (to_blood(&entries, TY_SequenceTypeEntry, &s)) h = rebuilt(&B_quick_store_rebuild_begin, key, 0, &s, decoys, st); else unread(st, "quick_store_rebuild");
    buf_free(entries); KEYS.drop(key); return h;
}
EXPORT uint64_t uniffi_vulti_ffi_fn_constructor_quickstore_rebuild_with(uint64_t key, uint64_t memo, Buf entries, uint32_t decoys, Status *st) {
    Slice s; uint64_t h = 0;
    if (to_blood(&entries, TY_SequenceTypeEntry, &s)) h = rebuilt(&B_quick_store_rebuild_with_begin, key, memo, &s, decoys, st); else unread(st, "quick_store_rebuild_with");
    buf_free(entries); KEYS.drop(key); obj_drop(memo); return h;
}
EXPORT uint64_t uniffi_vulti_ffi_fn_constructor_quickstore_rebuild_ranked(uint64_t key, uint64_t memo, Buf entries, Buf recent, uint32_t decoys, Status *st) {
    Slice s[2]; uint64_t h = 0;
    if (to_blood(&entries, TY_SequenceTypeEntry, &s[0]) && to_blood(&recent, TY_SequenceString, &s[1])) h = rebuilt(&B_quick_store_rebuild_ranked_begin, key, memo, s, decoys, st);
    else unread(st, "quick_store_rebuild_ranked");
    buf_free(entries); buf_free(recent); KEYS.drop(key); obj_drop(memo); return h;
}

/* ------------------------------------------- the identity's keys between steps */

/* The Rust reads the point before it asks for the seed. Blood says so of a point with no seed: what it says of a bad one, or that there is no seed. */
static int bad_point(Buf point, Status *st) {
    static const char SAYS[] = "invalid curve point"; Slice s[] = {str(point), {(const uint8_t *)"", 0}}; Buf none; Status said = {0, NOTHING};
    if (go(&B_own_identity, s, 0, 0, 0, 0, &none, &said)) { buf_free(none); return 0; }
    if (said.code == 1 && said.err.len == 8 + sizeof SAYS - 1 && !memcmp(said.err.data + 8, SAYS, sizeof SAYS - 1)) { *st = said; return 1; }
    buf_free(said.err); return 0;
}
EXPORT Buf uniffi_vulti_ffi_fn_func_own_identity(uint64_t id, Status *st) {
    Buf point = NOTHING, seed = NOTHING, why, got = NOTHING;
    if (!public_key(id, &point, &why)) refused(st, why);
    else if (bad_point(point, st)) {}
    else if (!pq_seed(id, &seed, &why)) refused(st, why);
    else { Slice s[] = {str(point), str(seed)}; if (go(&B_own_identity, s, 0, 0, 0, 0, &got, st)) got = give(&B_own_identity, got, TY_ByteArray, st); }
    buf_free(point); buf_free(seed); IDENTITIES.drop(id); return got;
}
EXPORT uint64_t uniffi_vulti_ffi_fn_constructor_sessioninitiator_new(Buf purpose, uint64_t id, Status *st) {
    Slice s; Buf point = NOTHING, why, got; uint64_t h = 0;
    if (!to_blood(&purpose, TY_TypeSessionPurpose, &s)) unread(st, "session_initiator_new");
    else if (!public_key(id, &point, &why)) refused(st, why);
    else { Slice a[] = {s, str(point)}; if (go(&B_session_initiator_new, a, 0, 0, 0, 0, &got, st)) h = give_object(&B_session_initiator_new, got, KIND_SessionInitiator, st); }
    if (h) OBJ(h)->identity = id; else IDENTITIES.drop(id);    /* kept for `finish`, freed with the object */
    buf_free(purpose); buf_free(point); return h;
}
EXPORT Buf uniffi_vulti_ffi_fn_method_sessioninitiator_finish(uint64_t i, Buf response, Buf allowed, Status *st) {
    Slice s[2]; Buf got = NOTHING, seed = NOTHING, message = NOTHING, signature = NOTHING, why; uint64_t step = 0, id = OBJ(i)->identity; int ok = 0;
    if (!bytes(response, &s[0]) || !to_blood(&allowed, TY_OptionalSequenceByteArray, &s[1])) unread(st, "session_initiator_finish");
    else if (go1(&B_session_initiator_finish_begin, s, 0, i, &got, st) && (step = give_object(&B_session_initiator_finish_begin, got, 0, st))) {
        if (!pq_seed(id, &seed, &why)) refused(st, why);
        else if (s[0] = str(seed), go1(&B_session_initiator_finish_sign, s, 0, step, &message, st)) {
            if (!sign(id, inner(message), &signature, &why)) refused(st, why);
            else { s[0] = str(signature); ok = go1(&B_session_initiator_finish_end, s, 0, step, &got, st); }
        }
    }
    /* InitiatorResult: Blood has the session first, UniFFI the message. */
    if (ok && got.len >= 12 && le32(got.data + 8) == got.len - 12) {
        Buf b = outward((Slice){got.data + 12, got.len - 12}); uint64_t h = __builtin_bswap64(obj_new(le64(got.data), KIND_SecureSession));
        add(&b, &h, 8); buf_free(got); got = b;
    } else if (ok) { panic(st, "session_initiator_finish_end", "an answer that does not read"); buf_free(got); got = NOTHING; }
    if (step) obj_drop(step);
    buf_free(seed); buf_free(message); buf_free(signature); buf_free(response); buf_free(allowed); obj_drop(i); return got;
}
EXPORT uint64_t uniffi_vulti_ffi_fn_constructor_sessionresponder_new(Buf qr, uint64_t id, Buf allowed, Status *st) {
    Slice s[2] = {str(qr)}; Buf got, point = NOTHING, seed = NOTHING, message = NOTHING, signature = NOTHING, why; uint64_t step = 0, h = 0;
    if (!to_blood(&allowed, TY_OptionalSequenceByteArray, &s[1])) unread(st, "session_responder_new");
    else if (go(&B_session_responder_new_begin, s, 0, 0, 0, 0, &got, st) && (step = give_object(&B_session_responder_new_begin, got, 0, st))) {
        if (!public_key(id, &point, &why) || !pq_seed(id, &seed, &why)) refused(st, why);
        else if (s[0] = str(point), s[1] = str(seed), go1(&B_session_responder_new_sign, s, 0, step, &message, st)) {
            if (!sign(id, inner(message), &signature, &why)) refused(st, why);
            else { s[0] = str(signature); if (go1(&B_session_responder_new_end, s, 0, step, &got, st)) h = give_object(&B_session_responder_new_end, got, KIND_SessionResponder, st); }
        }
    }
    if (step) obj_drop(step);
    buf_free(qr); buf_free(allowed); buf_free(point); buf_free(seed); buf_free(message); buf_free(signature); IDENTITIES.drop(id); return h;
}
