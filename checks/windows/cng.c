// cng.exe make|again|off    the calls that the released app makes for its two keys (WindowsKeys.kt) and its sealed files, on Windows' own key store, under names
// of this test's own. make: new keys in the software provider, both tried; again: another process opens them; off: they are deleted. The port of the keys is to
// make these calls. No key, secret or shared value is printed. The TPM's provider is asked too: whether there is one is said, and is no failure.
#include <windows.h>
#include <bcrypt.h>
#include <ncrypt.h>
#include <dpapi.h>
#include <stdio.h>
#include <string.h>
static int good, bad;
static void ok(const char *what, int is) { if (is) good++; else bad++; printf("%s %s\n", is ? "ok  " : "FAIL", what); }
#define ZERO(s) ((s) == 0)
typedef struct { BCRYPT_ECCKEY_BLOB h; BYTE xy[64]; } Pub;
typedef struct { BCRYPT_ECCKEY_BLOB h; BYTE xyd[96]; } Priv;
static const wchar_t *NAME[2] = { L"Vulti Blood test ECDH", L"Vulti Blood test ECDSA" };
static void hex(const char *s, BYTE *o) { for (; *s; s += 2) { unsigned b; sscanf(s, "%2x", &b); *o++ = (BYTE)b; } }

static int raw_soft(BCRYPT_KEY_HANDLE mine, BCRYPT_KEY_HANDLE theirs, BYTE out[32]) {
    BCRYPT_SECRET_HANDLE s = 0; ULONG n = 0;
    int is = ZERO(BCryptSecretAgreement(mine, theirs, &s, 0)) && ZERO(BCryptDeriveKey(s, BCRYPT_KDF_RAW_SECRET, NULL, out, 32, &n, 0)) && n == 32;
    if (s) BCryptDestroySecret(s);
    return is;
}
static int raw_kept(NCRYPT_PROV_HANDLE p, NCRYPT_KEY_HANDLE k, Pub *peer, BYTE out[32]) {
    NCRYPT_KEY_HANDLE t = 0; NCRYPT_SECRET_HANDLE s = 0; DWORD n = 0; peer->h.dwMagic = BCRYPT_ECDH_PUBLIC_P256_MAGIC;
    int is = ZERO(NCryptImportKey(p, 0, BCRYPT_ECCPUBLIC_BLOB, NULL, &t, (BYTE *)peer, sizeof *peer, 0)) && ZERO(NCryptSecretAgreement(k, t, &s, NCRYPT_SILENT_FLAG))
        && ZERO(NCryptDeriveKey(s, BCRYPT_KDF_RAW_SECRET, NULL, out, 32, &n, 0)) && n == 32;
    if (s) NCryptFreeObject(s);
    if (t) NCryptFreeObject(t);
    return is;
}
static int public_of(NCRYPT_KEY_HANDLE k, Pub *o) { DWORD n = 0; return ZERO(NCryptExportKey(k, 0, BCRYPT_ECCPUBLIC_BLOB, NULL, (BYTE *)o, sizeof *o, &n, 0)) && n == sizeof *o; }

// A shared value that is known, by Windows' software arithmetic: RFC 5903, 8.1. Says in which order "raw" comes.
static void known(BCRYPT_ALG_HANDLE dh) {
    Priv a = { { BCRYPT_ECDH_PRIVATE_P256_MAGIC, 32 } }; Pub b = { { BCRYPT_ECDH_PUBLIC_P256_MAGIC, 32 } }; BYTE want[32], got[32]; BCRYPT_KEY_HANDLE x = 0, y = 0;
    hex("DAD0B65394221CF9B051E1FECA5787D098DFE637FC90B9EF945D0C37725811805271A0461CDB8252D61F1C456FA3E59AB1F45B33ACCF5F58389E0577B8990BB3C88F01F510D9AC3F70A292DAA2316DE544E9AAB8AFE84049C62A9C57862D1433", a.xyd);
    hex("D12DFB5289C8D4F81208B70270398C342296970A0BCCB74C736FC7554494BF6356FBF3CA366CC23E8157854C13C58D6AAC23F046ADA30F8353E74F33039872AB", b.xy);
    hex("D6840F6B42F6EDAFD13116E0E12565202FEF8E9ECE7DCE03812464D04B9442DE", want);
    int is = ZERO(BCryptImportKeyPair(dh, NULL, BCRYPT_ECCPRIVATE_BLOB, &x, (BYTE *)&a, sizeof a, 0)) && ZERO(BCryptImportKeyPair(dh, NULL, BCRYPT_ECCPUBLIC_BLOB, &y, (BYTE *)&b, sizeof b, 0)) && raw_soft(x, y, got);
    int little = is, big = is; for (int i = 0; is && i < 32; i++) { little &= got[i] == want[31 - i]; big &= got[i] == want[i]; }
    ok("the known shared value of RFC 5903", little || big); printf("     its bytes come %s\n", little ? "little end first, as documented" : big ? "BIG end first" : "in no order known");
}
static void tried(NCRYPT_PROV_HANDLE p, NCRYPT_KEY_HANDLE k[2], int rounds) {
    BCRYPT_ALG_HANDLE dh = 0, dsa = 0; Pub mine, id; int same = 0, signs = 0, refused = 0;
    ok("Windows' software arithmetic opens", ZERO(BCryptOpenAlgorithmProvider(&dh, BCRYPT_ECDH_P256_ALGORITHM, NULL, 0)) && ZERO(BCryptOpenAlgorithmProvider(&dsa, BCRYPT_ECDSA_P256_ALGORITHM, NULL, 0)));
    known(dh); ok("both public keys are read", public_of(k[0], &mine) && public_of(k[1], &id));
    BCRYPT_KEY_HANDLE us = 0, who = 0;
    mine.h.dwMagic = BCRYPT_ECDH_PUBLIC_P256_MAGIC; BCryptImportKeyPair(dh, NULL, BCRYPT_ECCPUBLIC_BLOB, &us, (BYTE *)&mine, sizeof mine, 0); BCryptImportKeyPair(dsa, NULL, BCRYPT_ECCPUBLIC_BLOB, &who, (BYTE *)&id, sizeof id, 0);
    for (int i = 0; i < rounds; i++) {
        BCRYPT_KEY_HANDLE peer = 0; Pub pub; ULONG n = 0; BYTE a[32], b[32], hash[32], sig[64]; DWORD m = 0;
        if (ZERO(BCryptGenerateKeyPair(dh, &peer, 256, 0)) && ZERO(BCryptFinalizeKeyPair(peer, 0)) && ZERO(BCryptExportKey(peer, NULL, BCRYPT_ECCPUBLIC_BLOB, (BYTE *)&pub, sizeof pub, &n, 0))
            && raw_soft(peer, us, a) && raw_kept(p, k[0], &pub, b) && !memcmp(a, b, 32)) same++;
        if (peer) BCryptDestroyKey(peer);
        BCryptGenRandom(NULL, hash, 32, BCRYPT_USE_SYSTEM_PREFERRED_RNG);
        if (ZERO(NCryptSignHash(k[1], NULL, hash, 32, sig, 64, &m, NCRYPT_SILENT_FLAG)) && m == 64 && ZERO(BCryptVerifySignature(who, NULL, hash, 32, sig, 64, 0))) signs++;
        sig[i % 64] ^= 1; if (!ZERO(BCryptVerifySignature(who, NULL, hash, 32, sig, 64, 0))) refused++;
        SecureZeroMemory(a, 32); SecureZeroMemory(b, 32);
    }
    char t[120]; snprintf(t, sizeof t, "%d of %d shared values are the other side's", same, rounds); ok(t, same == rounds);
    snprintf(t, sizeof t, "%d of %d signatures verify, %d damaged ones do not", signs, rounds, refused); ok(t, signs == rounds && refused == rounds);
    BYTE o[256]; DWORD n = 0; const wchar_t *form[] = { BCRYPT_ECCPRIVATE_BLOB, NCRYPT_PKCS8_PRIVATE_KEY_BLOB, NCRYPT_OPAQUETRANSPORT_BLOB }; int out = 0;
    for (int i = 0; i < 2; i++) for (int f = 0; f < 3; f++) out += ZERO(NCryptExportKey(k[i], 0, form[f], NULL, NULL, 0, &n, NCRYPT_SILENT_FLAG)) || ZERO(NCryptExportKey(k[i], 0, form[f], NULL, o, sizeof o, &n, NCRYPT_SILENT_FLAG));
    SecureZeroMemory(o, sizeof o); ok("neither key can be taken out, in any of three forms", !out);
    if (us) BCryptDestroyKey(us);
    if (who) BCryptDestroyKey(who);
}
static NCRYPT_KEY_HANDLE made(NCRYPT_PROV_HANDLE p, int i, SECURITY_STATUS *why) {
    NCRYPT_KEY_HANDLE k = 0; DWORD none = 0;
    if ((*why = NCryptCreatePersistedKey(p, &k, i ? BCRYPT_ECDSA_P256_ALGORITHM : BCRYPT_ECDH_P256_ALGORITHM, NAME[i], 0, 0))) return 0;
    if ((*why = NCryptSetProperty(k, NCRYPT_EXPORT_POLICY_PROPERTY, (BYTE *)&none, 4, 0)) || (*why = NCryptFinalizeKey(k, NCRYPT_SILENT_FLAG))) { NCryptDeleteKey(k, 0); return 0; }
    return k;
}
static void sealed(void) {
    BYTE seed[32]; BCryptGenRandom(NULL, seed, 32, BCRYPT_USE_SYSTEM_PREFERRED_RNG);
    DATA_BLOB in = { 32, seed }, name = { 5, (BYTE *)"right" }, wrong = { 5, (BYTE *)"other" }, out = { 0 }, back = { 0 }, no = { 0 };
    int s = CryptProtectData(&in, NULL, &name, NULL, NULL, CRYPTPROTECT_UI_FORBIDDEN, &out); ok("DPAPI seals", s);
    ok("and opens it by the right name", s && CryptUnprotectData(&out, NULL, &name, NULL, NULL, CRYPTPROTECT_UI_FORBIDDEN, &back) && back.cbData == 32 && !memcmp(back.pbData, seed, 32));
    ok("by another name it does not", s && !CryptUnprotectData(&out, NULL, &wrong, NULL, NULL, CRYPTPROTECT_UI_FORBIDDEN, &no));
    if (s) out.pbData[out.cbData / 2] ^= 1;
    ok("nor when it is damaged", s && !CryptUnprotectData(&out, NULL, &name, NULL, NULL, CRYPTPROTECT_UI_FORBIDDEN, &no)); SecureZeroMemory(seed, 32);
}
int main(int n, char **a) {
    char w = n > 1 ? a[1][0] : 'm'; NCRYPT_PROV_HANDLE p = 0; NCRYPT_KEY_HANDLE k[2] = { 0 }; SECURITY_STATUS s = 0; setvbuf(stdout, NULL, _IONBF, 0);
    ok("the software provider opens", ZERO(NCryptOpenStorageProvider(&p, MS_KEY_STORAGE_PROVIDER, 0)));
    for (int i = 0; i < 2; i++) {
        SECURITY_STATUS there = NCryptOpenKey(p, &k[i], NAME[i], 0, NCRYPT_SILENT_FLAG);
        if (w == 'm') { if (ZERO(there)) NCryptDeleteKey(k[i], 0); k[i] = made(p, i, &s); if (!k[i]) printf("     create: %08lx\n", (unsigned long)s); ok(i ? "a signing key is made" : "a key for shared values is made", k[i] != 0); }
        else ok(i ? "the signing key is found again" : "the key for shared values is found again", ZERO(there));
    }
    if (w != 'o' && k[0] && k[1]) tried(p, k, w == 'm' ? 200 : 20);
    if (w == 'm') {
        sealed(); NCRYPT_PROV_HANDLE t = 0; NCRYPT_KEY_HANDLE x = 0; s = NCryptOpenStorageProvider(&t, MS_PLATFORM_CRYPTO_PROVIDER, 0);
        if (ZERO(s) && (x = made(t, 0, &s))) { NCryptDeleteKey(x, 0); puts("     the TPM's provider makes a key here"); } else printf("     no TPM here: %08lx\n", (unsigned long)s);
    }
    if (w == 'o') for (int i = 0; i < 2; i++) { NCRYPT_KEY_HANDLE x = 0; ok("deleted, and not found again", ZERO(NCryptDeleteKey(k[i], 0)) && !ZERO(NCryptOpenKey(p, &x, NAME[i], 0, NCRYPT_SILENT_FLAG))); }
    printf("%d good, %d bad\n", good, bad); return bad != 0;
}
