// This device's two keys in Windows' own key store, small secrets sealed for this account, and the person's check: the calls that the released app makes
// (WindowsKeys.kt, WindowsPlatform.kt, WindowsHello.kt), in its order, for windows/ui_shell/keys_win.blood, which decides everything. A private key never
// leaves the store; a shared value is the caller's to wipe, and the copies here are wiped.
#define WIN32_LEAN_AND_MEAN
#define COBJMACROS
#include <windows.h>
#include <bcrypt.h>
#include <ncrypt.h>
#include <dpapi.h>
#include <roapi.h>
#include <winstring.h>
#include <asyncinfo.h>
#include <windows.security.credentials.ui.h>
#include <userconsentverifierinterop.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct { BCRYPT_ECCKEY_BLOB h; BYTE xy[64]; } Pub;
typedef struct Key { NCRYPT_PROV_HANDLE store; NCRYPT_KEY_HANDLE key; SRWLOCK one; } Key;   // one use at a time
static wchar_t *wide(const uint8_t *s, uint64_t n) {
    int k = n && n < 4096 ? MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)s, (int)n, NULL, 0) : 0;
    wchar_t *w = k > 0 ? calloc((size_t)k + 1u, sizeof(*w)) : NULL;
    if (w) MultiByteToWideChar(CP_UTF8, 0, (const char *)s, (int)n, w, k);
    return w;
}

// The key of that name. `signs`: for signatures, else for shared values. `soft`: the software store, else the TPM's. `make`: a new one where there is none.
// 0, with `*why`: 0 it is not there; else what Windows said. `*why` is 1 with a key that was made now.
uint64_t vw_key_of(uint32_t signs, uint32_t soft, uint32_t make, const uint8_t *name, uint64_t n, int32_t *why, uint64_t one) {
    Key *k = calloc(1, sizeof(*k)); wchar_t *w = wide(name, n); SECURITY_STATUS s = NTE_NO_MEMORY; if (one != 1) { free(k); free(w); return 0; } *why = s;
    if (!k || !w) { free(k); free(w); return 0; }
    s = NCryptOpenStorageProvider(&k->store, soft ? MS_KEY_STORAGE_PROVIDER : MS_PLATFORM_CRYPTO_PROVIDER, 0);
    bool made = false;
    if (!s) {
        s = NCryptOpenKey(k->store, &k->key, w, 0, NCRYPT_SILENT_FLAG);
        if (s == NTE_BAD_KEYSET || s == NTE_NO_KEY || s == NTE_NOT_FOUND) {
            k->key = 0; s = 0;
            if (make) {
                DWORD none = 0;
                s = NCryptCreatePersistedKey(k->store, &k->key, signs ? BCRYPT_ECDSA_P256_ALGORITHM : BCRYPT_ECDH_P256_ALGORITHM, w, 0, 0);
                if (!s) {   // it is given out in no form
                    s = NCryptSetProperty(k->key, NCRYPT_EXPORT_POLICY_PROPERTY, (BYTE *)&none, 4, 0); if (!s) s = NCryptFinalizeKey(k->key, NCRYPT_SILENT_FLAG);
                    if (s) { NCryptDeleteKey(k->key, 0); k->key = 0; } else made = true;
                }
            }
        }
    }
    free(w); *why = s ? s : made ? 1 : 0;
    if (!s && k->key) { InitializeSRWLock(&k->one); return (uint64_t)(uintptr_t)k; }
    if (k->store) NCryptFreeObject(k->store);
    free(k); return 0;
}
// `gone`: the key goes from the store too.
void vw_key_end(uint64_t key, uint32_t gone) {
    Key *k = (Key *)(uintptr_t)key; if (!k) return;
    if (!gone || NCryptDeleteKey(k->key, 0)) NCryptFreeObject(k->key);
    NCryptFreeObject(k->store); free(k);
}
static bool public_blob(Key *k, Pub *p) { DWORD n = 0; return !NCryptExportKey(k->key, 0, BCRYPT_ECCPUBLIC_BLOB, NULL, (BYTE *)p, sizeof(*p), &n, 0) && n == sizeof(*p) && p->h.cbKey == 32; }
// X9.63, 65 bytes. 1: done.
int32_t vw_key_public(uint64_t key, uint8_t *out, uint64_t cap) {
    Key *k = (Key *)(uintptr_t)key; Pub p; if (!k || cap < 65) return 0;
    AcquireSRWLockExclusive(&k->one); bool ok = public_blob(k, &p); ReleaseSRWLockExclusive(&k->one);
    if (ok) { out[0] = 4; memcpy(out + 1, p.xy, 64); }
    return ok;
}
// The shared value with `peer` (X9.63), in the order that the store gives. 1: done. SECRET.
int32_t vw_key_agree(uint64_t key, const uint8_t *peer, uint64_t n, uint8_t *out, uint64_t cap) {
    Key *k = (Key *)(uintptr_t)key; if (!k || n != 65 || peer[0] != 4 || cap < 32) return 0;
    Pub p = { { BCRYPT_ECDH_PUBLIC_P256_MAGIC, 32 }, { 0 } }; memcpy(p.xy, peer + 1, 64);
    NCRYPT_KEY_HANDLE t = 0; NCRYPT_SECRET_HANDLE s = 0; DWORD got = 0;
    AcquireSRWLockExclusive(&k->one);
    bool ok = !NCryptImportKey(k->store, 0, BCRYPT_ECCPUBLIC_BLOB, NULL, &t, (BYTE *)&p, sizeof(p), 0) && !NCryptSecretAgreement(k->key, t, &s, NCRYPT_SILENT_FLAG)
        && !NCryptDeriveKey(s, BCRYPT_KDF_RAW_SECRET, NULL, out, 32, &got, 0) && got == 32;
    if (s) NCryptFreeObject(s);
    if (t) NCryptFreeObject(t);
    ReleaseSRWLockExclusive(&k->one);
    if (!ok) SecureZeroMemory(out, 32);
    return ok;
}
// r and s over a hash of 32 bytes, big end first. 1: done.
int32_t vw_key_sign(uint64_t key, const uint8_t *hash, uint64_t n, uint8_t *out, uint64_t cap) {
    Key *k = (Key *)(uintptr_t)key; DWORD got = 0; if (!k || n != 32 || cap < 64) return 0;
    AcquireSRWLockExclusive(&k->one); bool ok = !NCryptSignHash(k->key, NULL, (BYTE *)hash, 32, out, 64, &got, NCRYPT_SILENT_FLAG) && got == 64; ReleaseSRWLockExclusive(&k->one);
    return ok;
}
// Whether the signature is that key's, by Windows' software arithmetic and not the store's own.
int32_t vw_key_verify(const uint8_t *point, uint64_t pn, const uint8_t *hash, uint64_t n, const uint8_t *sig, uint64_t sn) {
    if (pn != 65 || n != 32 || sn != 64) return 0;
    Pub p = { { BCRYPT_ECDSA_PUBLIC_P256_MAGIC, 32 }, { 0 } }; memcpy(p.xy, point + 1, 64); BCRYPT_ALG_HANDLE a = 0; BCRYPT_KEY_HANDLE k = 0;
    bool ok = !BCryptOpenAlgorithmProvider(&a, BCRYPT_ECDSA_P256_ALGORITHM, NULL, 0) && !BCryptImportKeyPair(a, NULL, BCRYPT_ECCPUBLIC_BLOB, &k, (BYTE *)&p, sizeof(p), 0)
        && !BCryptVerifySignature(k, NULL, (BYTE *)hash, 32, (BYTE *)sig, 64, 0);
    if (k) BCryptDestroyKey(k);
    if (a) BCryptCloseAlgorithmProvider(a, 0);
    return ok;
}

// DPAPI, for this account, without a question. `name` binds it (the entropy). The length, or -1. SECRET: what is sealed, and what an opened one gives.
int64_t vw_sealed(uint32_t open, const uint8_t *name, uint64_t nn, const uint8_t *in, uint64_t n, uint8_t *out, uint64_t cap) {
    DATA_BLOB i = { (DWORD)n, (BYTE *)in }, e = { (DWORD)nn, (BYTE *)name }, o = { 0 }; int64_t r = -1; if (n > 65536 || nn > 4096) return -1;
    if (open ? CryptUnprotectData(&i, NULL, &e, NULL, NULL, CRYPTPROTECT_UI_FORBIDDEN, &o) : CryptProtectData(&i, L"Vulti", &e, NULL, NULL, CRYPTPROTECT_UI_FORBIDDEN, &o)) {
        if (o.cbData <= cap) { memcpy(out, o.pbData, o.cbData); r = o.cbData; }
        SecureZeroMemory(o.pbData, o.cbData); LocalFree(o.pbData);
    }
    return r;
}

// ---- Windows Hello, in front of the app's window. NOT RUN YET: it needs a person and a PC with a PIN.

static const IID STATICS = { 0xAF4F3F91, 0x564C, 0x4DDC, { 0xB8, 0xB5, 0x97, 0x34, 0x47, 0x62, 0x7C, 0x65 } }, INTEROP = { 0x39E050C3, 0x4E74, 0x441A, { 0x8D, 0xC0, 0xB8, 0x11, 0x04, 0xDF, 0x94, 0x9C } },
    SAID_OP = { 0xFD596FFD, 0x2318, 0x558F, { 0x9D, 0xBE, 0xD2, 0x1D, 0xF4, 0x37, 0x64, 0xA5 } };   // the SDK's, which are in none of its libraries
static BOOL CALLBACK ours(HWND w, LPARAM to) {
    DWORD pid = 0; wchar_t t[16]; GetWindowThreadProcessId(w, &pid);
    if (pid == GetCurrentProcessId() && IsWindowVisible(w) && GetWindowTextW(w, t, 16) && !lstrcmpW(t, L"Vulti")) { *(HWND *)to = w; return FALSE; }
    return TRUE;
}
// What the operation came to, or -1: cancelled, failed, or `ms` went by.
static int came(IInspectable *op, HRESULT (*result)(IInspectable *, int *), DWORD ms) {
    IAsyncInfo *i = NULL; int r = -1; if (FAILED(IInspectable_QueryInterface(op, &IID_IAsyncInfo, (void **)&i))) return -1;
    for (ULONGLONG end = GetTickCount64() + ms;; Sleep(50)) {
        AsyncStatus s = Error; if (FAILED(IAsyncInfo_get_Status(i, &s))) break;
        if (s == Completed) { if (FAILED(result(op, &r))) r = -1; break; }
        if (s != Started) break;
        if (GetTickCount64() > end) { IAsyncInfo_Cancel(i); break; }
    }
    IAsyncInfo_Close(i); IAsyncInfo_Release(i); return r;
}
typedef __FIAsyncOperation_1_Windows__CSecurity__CCredentials__CUI__CUserConsentVerifierAvailability HasOp;
typedef __FIAsyncOperation_1_Windows__CSecurity__CCredentials__CUI__CUserConsentVerificationResult SaidOp;
static HRESULT has_result(IInspectable *op, int *r) { __x_ABI_CWindows_CSecurity_CCredentials_CUI_CUserConsentVerifierAvailability v; HRESULT h = ((HasOp *)op)->lpVtbl->GetResults((HasOp *)op, &v); *r = (int)v; return h; }
static HRESULT said_result(IInspectable *op, int *r) { __x_ABI_CWindows_CSecurity_CCredentials_CUI_CUserConsentVerificationResult v; HRESULT h = ((SaidOp *)op)->lpVtbl->GetResults((SaidOp *)op, &v); *r = (int)v; return h; }
static void *factory(REFIID iid) {
    static const wchar_t name[] = L"Windows.Security.Credentials.UI.UserConsentVerifier"; HSTRING_HEADER h; HSTRING s; void *f = NULL;
    return SUCCEEDED(WindowsCreateStringReference(name, ARRAYSIZE(name) - 1, &h, &s)) && SUCCEEDED(RoGetActivationFactory(s, iid, &f)) ? f : NULL;
}
// ask 0: whether there is a check here at all. 1: it is asked, with `reason`. 2: `reason` is only told, in a box of Windows' own. 1: yes. 0: no, whatever the cause.
int32_t vw_person(uint32_t ask, const uint8_t *reason, uint64_t n) {
    if (ask == 2) { wchar_t *t = wide(reason, n); HWND h = NULL; EnumWindows(ours, (LPARAM)&h); if (t) MessageBoxW(h, t, L"Vulti", MB_OK | MB_ICONINFORMATION); free(t); return 0; }
    HRESULT ro = RoInitialize(RO_INIT_MULTITHREADED); int r = -1;
    if (!ask) {
        __x_ABI_CWindows_CSecurity_CCredentials_CUI_CIUserConsentVerifierStatics *f = factory(&STATICS); HasOp *op = NULL;
        if (f) { if (SUCCEEDED(f->lpVtbl->CheckAvailabilityAsync(f, &op)) && op) { r = came((IInspectable *)op, has_result, 10000); op->lpVtbl->Release(op); } f->lpVtbl->Release(f); }
    } else {
        IUserConsentVerifierInterop *f = factory(&INTEROP); wchar_t *w = wide(reason, n); HSTRING s = NULL; SaidOp *op = NULL; HWND h = NULL;
        EnumWindows(ours, (LPARAM)&h); if (!h) h = GetForegroundWindow();
        if (f && w && SUCCEEDED(WindowsCreateString(w, (UINT32)min(lstrlenW(w), 200), &s))
            && SUCCEEDED(f->lpVtbl->RequestVerificationForWindowAsync(f, h, s, &SAID_OP, (void **)&op)) && op) {
            r = came((IInspectable *)op, said_result, 5 * 60000); op->lpVtbl->Release(op);
        }
        if (s) WindowsDeleteString(s);
        free(w); if (f) f->lpVtbl->Release(f);
    }
    if (SUCCEEDED(ro)) RoUninitialize();
    return r == 0;   // Available, Verified
}
