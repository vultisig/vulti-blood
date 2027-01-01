// Pictures by Windows' own codecs (WIC), a PDF page by Windows' own reader (Windows.Data.Pdf), and a public page of the web by WinHTTP, for
// windows/ui_shell/hands_win.blood. All in memory: no file is written, and what this file holds is wiped. Each call waits, so none is made on the thread that draws.
#define WIN32_LEAN_AND_MEAN
#define COBJMACROS
#define CINTERFACE
#include <windows.h>
#include <objbase.h>
#include <propvarutil.h>
#include <roapi.h>
#include <shcore.h>
#include <wincodec.h>
#include <windows.data.pdf.h>
#include <windows.media.ocr.h>
#include <winhttp.h>
#include <winstring.h>
#include <stdbool.h>
#include <stdint.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define END(T, p) do { if (p) { T##_Release(p); (p) = NULL; } } while (0)
static void wiped(void *p, size_t n) { if (p) { SecureZeroMemory(p, n); free(p); } }

// ---- What an answer is until it is taken.
typedef struct { uint8_t *b; uint64_t n; uint32_t w, h; } Out;
static uint64_t given(uint8_t *b, uint64_t n, uint32_t w, uint32_t h) { Out *o = b ? calloc(1, sizeof(*o)) : NULL; if (!o) { wiped(b, (size_t)n); return 0; } *o = (Out){ b, n, w, h }; return (uint64_t)(uintptr_t)o; }
void vp_about(uint64_t at, uint64_t *out, uint64_t three) { Out *o = (Out *)(uintptr_t)at; if (three == 3) { out[0] = o->n; out[1] = o->w; out[2] = o->h; } }
void vp_take(uint64_t at, uint8_t *out, uint64_t cap) { Out *o = (Out *)(uintptr_t)at; if (cap == o->n) memcpy(out, o->b, (size_t)o->n); wiped(o->b, (size_t)o->n); free(o); }

// ---- A stream in memory that wipes what it leaves, for WIC and for Windows.Data.Pdf, whose threads are its own.
typedef struct { IStream i; LONG refs; SRWLOCK one; uint8_t *b; uint64_t n, cap, at; const uint8_t *lent; } Mem;
#define MEM Mem *m = (Mem *)me
static HRESULT STDMETHODCALLTYPE m_query(IStream *me, REFIID id, void **out) {
    if (!IsEqualIID(id, &IID_IUnknown) && !IsEqualIID(id, &IID_IStream) && !IsEqualIID(id, &IID_ISequentialStream) && !IsEqualIID(id, &IID_IAgileObject)) { *out = NULL; return E_NOINTERFACE; }
    IStream_AddRef(me); *out = me; return S_OK;
}
static ULONG STDMETHODCALLTYPE m_add(IStream *me) { MEM; return (ULONG)InterlockedIncrement(&m->refs); }
static ULONG STDMETHODCALLTYPE m_drop(IStream *me) { MEM; LONG n = InterlockedDecrement(&m->refs); if (!n) { wiped(m->b, (size_t)m->cap); free(m); } return (ULONG)n; }
static HRESULT STDMETHODCALLTYPE m_read(IStream *me, void *to, ULONG n, ULONG *done) {
    MEM; AcquireSRWLockExclusive(&m->one); uint64_t k = m->at < m->n ? min(m->n - m->at, n) : 0;
    if (k) { memcpy(to, (m->lent ? m->lent : m->b) + m->at, (size_t)k); m->at += k; } ReleaseSRWLockExclusive(&m->one);
    if (done) *done = (ULONG)k; return k == n ? S_OK : S_FALSE;
}
static bool room(Mem *m, uint64_t n) {
    if (m->lent || n > 1ull << 31) return false; if (n <= m->cap) return true;
    uint64_t c = max(n, m->cap * 2 + 65536); uint8_t *b = calloc(1, (size_t)c); if (!b) return false; if (m->b) memcpy(b, m->b, (size_t)m->n); wiped(m->b, (size_t)m->cap); m->b = b; m->cap = c; return true;
}
static HRESULT STDMETHODCALLTYPE m_write(IStream *me, const void *from, ULONG n, ULONG *done) {
    MEM; AcquireSRWLockExclusive(&m->one); bool ok = room(m, m->at + n); if (ok) { memcpy(m->b + m->at, from, n); m->at += n; if (m->at > m->n) m->n = m->at; } ReleaseSRWLockExclusive(&m->one);
    if (done) *done = ok ? n : 0; return ok ? S_OK : STG_E_MEDIUMFULL;
}
static HRESULT STDMETHODCALLTYPE m_seek(IStream *me, LARGE_INTEGER by, DWORD from, ULARGE_INTEGER *now) {
    MEM; AcquireSRWLockExclusive(&m->one); int64_t a = by.QuadPart + (from == STREAM_SEEK_CUR ? (int64_t)m->at : from == STREAM_SEEK_END ? (int64_t)m->n : 0); bool ok = from <= STREAM_SEEK_END && a >= 0; if (ok) m->at = (uint64_t)a;
    if (ok && now) now->QuadPart = m->at; ReleaseSRWLockExclusive(&m->one); return ok ? S_OK : STG_E_INVALIDFUNCTION;
}
static HRESULT STDMETHODCALLTYPE m_size(IStream *me, ULARGE_INTEGER n) { MEM; AcquireSRWLockExclusive(&m->one); bool ok = room(m, n.QuadPart); if (ok) { if (n.QuadPart < m->n) SecureZeroMemory(m->b + n.QuadPart, (size_t)(m->n - n.QuadPart)); m->n = n.QuadPart; } ReleaseSRWLockExclusive(&m->one); return ok ? S_OK : STG_E_MEDIUMFULL; }
static HRESULT STDMETHODCALLTYPE m_copy(IStream *me, IStream *to, ULARGE_INTEGER n, ULARGE_INTEGER *r, ULARGE_INTEGER *w) { (void)me; (void)to; (void)n; (void)r; (void)w; return E_NOTIMPL; }
static HRESULT STDMETHODCALLTYPE m_commit(IStream *me, DWORD f) { (void)me; (void)f; return S_OK; }
static HRESULT STDMETHODCALLTYPE m_revert(IStream *me) { (void)me; return S_OK; }
static HRESULT STDMETHODCALLTYPE m_lock(IStream *me, ULARGE_INTEGER a, ULARGE_INTEGER n, DWORD k) { (void)me; (void)a; (void)n; (void)k; return STG_E_INVALIDFUNCTION; }
static HRESULT STDMETHODCALLTYPE m_stat(IStream *me, STATSTG *s, DWORD f) { MEM; (void)f; memset(s, 0, sizeof(*s)); s->type = STGTY_STREAM; s->grfMode = m->lent ? STGM_READ : STGM_READWRITE; AcquireSRWLockShared(&m->one); s->cbSize.QuadPart = m->n; ReleaseSRWLockShared(&m->one); return S_OK; }
static HRESULT STDMETHODCALLTYPE m_clone(IStream *me, IStream **out) { (void)me; *out = NULL; return E_NOTIMPL; }
static IStreamVtbl MEMORY = { m_query, m_add, m_drop, m_read, m_write, m_seek, m_size, m_copy, m_commit, m_revert, m_lock, m_lock, m_stat, m_clone };
// `lent`: read alone, and only until the caller has its answer. NULL: an empty one to write.
static Mem *memory(const uint8_t *lent, uint64_t n) { Mem *m = calloc(1, sizeof(*m)); if (m) { m->i.lpVtbl = &MEMORY; m->refs = 1; m->lent = lent; m->n = n; InitializeSRWLock(&m->one); } return m; }

// ---- Pictures.
static IWICImagingFactory *codecs(void) { IWICImagingFactory *f = NULL; return SUCCEEDED(CoCreateInstance(&CLSID_WICImagingFactory, NULL, CLSCTX_INPROC_SERVER, &IID_IWICImagingFactory, (void **)&f)) ? f : NULL; }
// As the camera held it: Exif's 1 to 8.
static UINT turned(IWICBitmapFrameDecode *f) {
    IWICMetadataQueryReader *q = NULL; PROPVARIANT v; PropVariantInit(&v); UINT o = 1;
    if (SUCCEEDED(IWICBitmapFrameDecode_GetMetadataQueryReader(f, &q)) && q) {
        static const wchar_t *const where[] = { L"System.Photo.Orientation", L"/app1/ifd/{ushort=274}", L"/ifd/{ushort=274}" };
        for (int i = 0; i < 3 && o == 1; i++) { if (SUCCEEDED(IWICMetadataQueryReader_GetMetadataByName(q, where[i], &v)) && v.vt == VT_UI2 && v.uiVal >= 1 && v.uiVal <= 8) o = v.uiVal; PropVariantClear(&v); }
        IWICMetadataQueryReader_Release(q);
    }
    return o;
}
// The picture's colours as sRGB, if it brings a profile of its own.
static IWICBitmapSource *in_srgb(IWICImagingFactory *f, IWICBitmapFrameDecode *frame) {
    IWICColorContext *own = NULL, *srgb = NULL; IWICColorTransform *t = NULL; UINT n = 0; WICColorContextType kind = WICColorContextUninitialized; bool ok = false;
    if (SUCCEEDED(IWICImagingFactory_CreateColorContext(f, &own)) && SUCCEEDED(IWICBitmapFrameDecode_GetColorContexts(frame, 1, &own, &n)) && n && SUCCEEDED(IWICColorContext_GetType(own, &kind)) && kind == WICColorContextProfile
        && SUCCEEDED(IWICImagingFactory_CreateColorContext(f, &srgb)) && SUCCEEDED(IWICColorContext_InitializeFromExifColorSpace(srgb, 1)) && SUCCEEDED(IWICImagingFactory_CreateColorTransformer(f, &t)))
        ok = SUCCEEDED(IWICColorTransform_Initialize(t, (IWICBitmapSource *)frame, own, srgb, &GUID_WICPixelFormat32bppBGRA));
    END(IWICColorContext, own); END(IWICColorContext, srgb); if (!ok) END(IWICColorTransform, t);
    return (IWICBitmapSource *)t;
}
static bool sized(IWICBitmapSource *s, UINT *w, UINT *h) { return SUCCEEDED(IWICBitmapSource_GetSize(s, w, h)) && *w && *h && *w <= 65535 && *h <= 65535; }
static IWICBitmapFrameDecode *first(IWICImagingFactory *f, IStream *s) {
    IWICBitmapDecoder *d = NULL; IWICBitmapFrameDecode *r = NULL; if (SUCCEEDED(IWICImagingFactory_CreateDecoderFromStream(f, s, NULL, WICDecodeMetadataCacheOnDemand, &d)) && FAILED(IWICBitmapDecoder_GetFrame(d, 0, &r))) r = NULL;
    END(IWICBitmapDecoder, d); return r;
}
static uint64_t decoded(IStream *s, uint64_t side) {
    IWICImagingFactory *f = codecs(); if (!f) return 0; IWICBitmapFrameDecode *frame = first(f, s); IWICBitmapSource *own = NULL, *now = (IWICBitmapSource *)frame; IWICFormatConverter *c = NULL; IWICBitmapScaler *z = NULL;
    UINT w = 0, h = 0, tw = 0, th = 0; uint8_t *px = NULL, *out = NULL; uint64_t n = 0;
    if (frame && sized(now, &w, &h) && side && side <= 16384) {
        tw = w; th = h; if (max(w, h) > side) { double k = (double)side / max(w, h); tw = max(1u, (UINT)(w * k + 0.5)); th = max(1u, (UINT)(h * k + 0.5)); }
        n = (uint64_t)tw * th * 4u; UINT o = turned(frame); own = in_srgb(f, frame); if (own) now = own;
        bool ok = SUCCEEDED(IWICImagingFactory_CreateFormatConverter(f, &c)) && SUCCEEDED(IWICFormatConverter_Initialize(c, now, &GUID_WICPixelFormat32bppPBGRA, WICBitmapDitherTypeNone, NULL, 0.0, WICBitmapPaletteTypeCustom)); now = (IWICBitmapSource *)c;
        if (ok && (tw != w || th != h)) { ok = SUCCEEDED(IWICImagingFactory_CreateBitmapScaler(f, &z)) && SUCCEEDED(IWICBitmapScaler_Initialize(z, now, tw, th, WICBitmapInterpolationModeFant)); now = (IWICBitmapSource *)z; }
        ok = ok && (px = malloc((size_t)n)) && (out = malloc((size_t)n)) && SUCCEEDED(IWICBitmapSource_CopyPixels(now, NULL, tw * 4u, (UINT)n, px));
        if (ok) {
            // On white, upright, red first.
            bool side_on = o >= 5; UINT dw = side_on ? th : tw, dh = side_on ? tw : th; uint8_t *to = out;
            for (UINT y = 0; y < dh; y++) for (UINT x = 0; x < dw; x++, to += 4) {
                UINT u = side_on ? y : x, v = side_on ? x : y; if (o == 2 || o == 3 || o == 7 || o == 8) u = tw - 1 - u; if (o == 3 || o == 4 || o == 6 || o == 7) v = th - 1 - v;
                const uint8_t *p = px + ((size_t)v * tw + u) * 4u; UINT more = 255u - p[3];
                for (int i = 0; i < 3; i++) { UINT q = p[2 - i] + more; to[i] = (uint8_t)min(q, 255u); } to[3] = 255;
            }
            tw = dw; th = dh;
        }
        if (!ok) { wiped(out, (size_t)n); out = NULL; }
    }
    wiped(px, (size_t)n); END(IWICBitmapScaler, z); END(IWICFormatConverter, c); END(IWICBitmapSource, own); END(IWICBitmapFrameDecode, frame); IWICImagingFactory_Release(f);
    return out ? given(out, n, tw, th) : 0;
}
#define COM(...) HRESULT com = CoInitializeEx(NULL, COINIT_MULTITHREADED); uint64_t r = 0; __VA_ARGS__ if (SUCCEEDED(com)) CoUninitialize(); return r;
// Four bytes a pixel, red, green, blue, 255; the longest side at most `side`. 0: no picture.
uint64_t vp_pixels(const uint8_t *b, uint64_t n, uint64_t side) { COM({ Mem *m = memory(b, n); if (m) { r = decoded(&m->i, side); IStream_Release(&m->i); } }) }
uint64_t vp_longest(const uint8_t *b, uint64_t n) {
    COM({ Mem *m = memory(b, n); IWICImagingFactory *f = codecs(); IWICBitmapFrameDecode *p = m && f ? first(f, &m->i) : NULL; UINT w, h; if (p && sized((IWICBitmapSource *)p, &w, &h)) r = max(w, h);
        END(IWICBitmapFrameDecode, p); END(IWICImagingFactory, f); if (m) IStream_Release(&m->i); })
}
// ---- What lies on the clipboard. 1: text, UTF-8; 2: an image file, 3: a DIB with room for its file header, 4: TIFF. The answer is the caller's to take. SECRET, both.
static HANDLE on_board(UINT f, SIZE_T *n) { HANDLE h = GetClipboardData(f); *n = h ? GlobalSize(h) : 0; return *n ? h : NULL; }
int32_t vp_board(uint64_t *out, uint64_t one) {
    if (one != 1) return 0;
    *out = 0;
    bool open = false;
    for (int i = 0; i < 10 && !(open = OpenClipboard(NULL)); i++) Sleep(10);
    if (!open) return 0;
    SIZE_T n = 0; int32_t kind = 0; HANDLE h = on_board(CF_UNICODETEXT, &n);
    if (h) {
        const wchar_t *w = GlobalLock(h);
        if (w) {
            // CF_UNICODETEXT includes its terminator. Bound the search even if
            // another program supplied an oversized or malformed allocation.
            size_t limit = min(n / sizeof(*w), 1u << 20), k = 0;
            while (k < limit && w[k]) k++;
            if (k && k < limit) {
                int m = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, w, (int)k, NULL, 0, NULL, NULL);
                uint8_t *b = m > 0 ? malloc((size_t)m) : NULL;
                if (b) {
                    if (WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, w, (int)k, (char *)b, m, NULL, NULL) == m) {
                        *out = given(b, (uint64_t)m, 0, 0);
                        if (*out) kind = 1;
                    } else wiped(b, (size_t)m);
                }
            }
            GlobalUnlock(h);
        }
    }
    // An empty text slot may accompany a real image on the same clipboard.
    if (!kind) {
        // A browser or editor may provide only its registered format.
        const wchar_t *names[] = {L"PNG", L"image/png", L"JFIF", L"image/jpeg", L"GIF", L"image/gif",
                                  L"WebP", L"image/webp", L"image/bmp", L"image/x-ms-bmp"};
        const size_t count = sizeof(names) / sizeof(names[0]);
        // Try MIME aliases after all preferred image and scanner formats.
        const wchar_t *aliases[] = {L"image/pjpeg", L"image/x-bmp"};
        const size_t first_alias = count + 4;
        for (size_t i = 0; i < first_alias + sizeof(aliases) / sizeof(aliases[0]) && !kind; i++) {
            UINT f;
            if (i < count) f = RegisterClipboardFormatW(names[i]);
            else if (i == count) f = CF_DIB;
            else if (i == count + 1) f = CF_DIBV5;
            else if (i == count + 2) f = CF_TIFF;
            else if (i == count + 3) f = RegisterClipboardFormatW(L"image/tiff");
            else f = RegisterClipboardFormatW(aliases[i - first_alias]);
            if (!f || !(h = on_board(f, &n)) || n >= 1u << 28) continue;
            const uint8_t *p = GlobalLock(h);
            if (!p) continue;
            size_t extra = f == CF_DIB || f == CF_DIBV5 ? 14 : 0;
            uint8_t *b = malloc(n + extra);
            if (b) {
                if (extra) memset(b, 0, extra);
                memcpy(b + extra, p, n);
                *out = given(b, n + extra, 0, 0);
                if (*out) kind = extra ? 3 : (i < count || i >= first_alias) ? 2 : 4;
            }
            GlobalUnlock(h);
        }
    }
    CloseClipboard(); return kind;
}

// ---- A PDF.
static const IID READER = { 0x433A0B5F, 0xC007, 0x4788, { 0x90, 0xF2, 0x08, 0x14, 0x3D, 0x92, 0x25, 0x99 } }, HOW = { 0x3C98056F, 0xB7CF, 0x4C29, { 0x9A, 0x04, 0x52, 0xD9, 0x02, 0x67, 0xF4, 0x25 } },
    RANDOM = { 0x905A0FE1, 0xBC53, 0x11DF, { 0x8C, 0x49, 0x00, 0x1E, 0x4F, 0xC6, 0x86, 0xDA } };   // the SDK's, which are in none of its libraries
#define PDF(T) __x_ABI_CWindows_CData_CPdf_CI##T
static bool over(void *op, DWORD ms) {
    IAsyncInfo *i = NULL; bool ok = false; if (FAILED(IUnknown_QueryInterface((IUnknown *)op, &IID_IAsyncInfo, (void **)&i))) return false;
    for (ULONGLONG end = GetTickCount64() + ms;; Sleep(5)) { AsyncStatus s = Error; if (FAILED(IAsyncInfo_get_Status(i, &s)) || s != Started) { ok = s == Completed; break; } if (GetTickCount64() > end) { IAsyncInfo_Cancel(i); break; } }
    IAsyncInfo_Release(i); return ok;
}
// One zero-based page on white. Report the count only with decoded pixels.
// The async reader takes a copy and never retains the caller's output slice.
uint64_t vp_page_at(const uint8_t *b, uint64_t n, uint64_t side, uint64_t page, uint32_t *count, uint64_t len) {
    if (!count || len != 1) return 0;
    *count = 0;
    if (!b || !n || n >= (1u << 31) || !side || side > 8192 || page >= UINT32_MAX) return 0;
    HRESULT ro = RoInitialize(RO_INIT_MULTITHREADED); uint64_t r = 0; HSTRING_HEADER h; HSTRING s; PDF(PdfDocumentStatics) *f = NULL; PDF(PdfPageRenderOptions) *how = NULL; IInspectable *made = NULL; PDF(PdfDocument) *d = NULL; PDF(PdfPage) *p = NULL;
    __x_ABI_CWindows_CStorage_CStreams_CIRandomAccessStream *in = NULL, *out = NULL; __FIAsyncOperation_1_Windows__CData__CPdf__CPdfDocument *load = NULL; __x_ABI_CWindows_CFoundation_CIAsyncAction *draw = NULL; __x_ABI_CWindows_CFoundation_CSize size = { 0, 0 };
    // A copy: a reader that did not stop in time still holds the stream, not the caller's bytes.
    Mem *from = memory(NULL, 0), *to = memory(NULL, 0); bool ok = from && to && room(from, n); if (ok) { memcpy(from->b, b, (size_t)n); from->n = n; }
#define NAMED(x) SUCCEEDED(WindowsCreateStringReference(x, ARRAYSIZE(x) - 1, &h, &s))
    ok = ok && NAMED(RuntimeClass_Windows_Data_Pdf_PdfDocument) && SUCCEEDED(RoGetActivationFactory(s, &READER, (void **)&f)) && NAMED(RuntimeClass_Windows_Data_Pdf_PdfPageRenderOptions) && SUCCEEDED(RoActivateInstance(s, &made)) && SUCCEEDED(IInspectable_QueryInterface(made, &HOW, (void **)&how));
    ok = ok && SUCCEEDED(CreateRandomAccessStreamOverStream(&from->i, BSOS_DEFAULT, &RANDOM, (void **)&in)) && SUCCEEDED(CreateRandomAccessStreamOverStream(&to->i, BSOS_DEFAULT, &RANDOM, (void **)&out));
    ok = ok && SUCCEEDED(f->lpVtbl->LoadFromStreamAsync(f, in, &load)) && over(load, 20000) && SUCCEEDED(load->lpVtbl->GetResults(load, &d)) && d;
    boolean locked = 1; UINT32 pages = 0; ok = ok && SUCCEEDED(d->lpVtbl->get_IsPasswordProtected(d, &locked)) && !locked && SUCCEEDED(d->lpVtbl->get_PageCount(d, &pages)) && pages;
    ok = ok && page < pages && SUCCEEDED(d->lpVtbl->GetPage(d, (UINT32)page, &p)) && p && SUCCEEDED(p->lpVtbl->get_Size(p, &size)) && isfinite(size.Width) && isfinite(size.Height) && size.Width >= 1 && size.Height >= 1;
    if (ok) {
        double k = (double)side / max(size.Width, size.Height); __x_ABI_CWindows_CUI_CColor white = { 255, 255, 255, 255 };
        ok = SUCCEEDED(how->lpVtbl->put_DestinationWidth(how, max(1u, (UINT32)(size.Width * k + 0.5)))) && SUCCEEDED(how->lpVtbl->put_DestinationHeight(how, max(1u, (UINT32)(size.Height * k + 0.5)))) && SUCCEEDED(how->lpVtbl->put_BackgroundColor(how, white)) && SUCCEEDED(how->lpVtbl->put_IsIgnoringHighContrast(how, 1))
            && SUCCEEDED(p->lpVtbl->RenderWithOptionsToStreamAsync(p, out, how, &draw)) && over(draw, 20000) && SUCCEEDED(draw->lpVtbl->GetResults(draw));
    }
    if (ok) { to->at = 0; r = decoded(&to->i, side); if (r) *count = pages; }
#define GO(x) if (x) (x)->lpVtbl->Release(x)
    GO(draw); GO(p); GO(d); GO(load); GO(in); GO(out); GO(how); GO(made); GO(f); if (from) IStream_Release(&from->i); if (to) IStream_Release(&to->i); if (SUCCEEDED(ro)) RoUninitialize();
    return r;
}

// Keep the first-page entry point for the standard Images service.
uint64_t vp_page(const uint8_t *b, uint64_t n, uint64_t side) {
    uint32_t count;
    return vp_page_at(b, n, side, 0, &count, 1);
}

// ---- The local language packs, via Windows.Media.Ocr. The SDK declares
// IBufferByteAccess only for C++ (robuffer.h). Its C ABI is IUnknown + Buffer.
typedef struct VpAccess VpAccess;
typedef struct { IUnknownVtbl unknown; HRESULT (STDMETHODCALLTYPE *Buffer)(VpAccess *, BYTE **); } VpAccessVtbl;
struct VpAccess { const VpAccessVtbl *lpVtbl; };
#define OCR(T) __x_ABI_CWindows_CMedia_COcr_CI##T
#define IMG(T) __x_ABI_CWindows_CGraphics_CImaging_CI##T
#define BUF(T) __x_ABI_CWindows_CStorage_CStreams_CI##T

// Windows keeps no promise about what it frees: the copy of the page that it read is wiped before it is let go. MemoryBuffer.h is for C++ only, too.
typedef struct VpBytes VpBytes;
typedef struct { IUnknownVtbl unknown; HRESULT (STDMETHODCALLTYPE *GetBuffer)(VpBytes *, BYTE **, UINT32 *); } VpBytesVtbl;
struct VpBytes { const VpBytesVtbl *lpVtbl; };
static void wiped_bitmap(IMG(SoftwareBitmap) *bitmap) {
    static const IID memory_id = { 0xfbc4dd2a,0x245b,0x11e4,{0xaf,0x98,0x68,0x94,0x23,0x26,0x0c,0xf8} }, bytes_id = { 0x5b0d3235,0x4dba,0x4d44,{0x86,0x5e,0x8f,0x1d,0x0e,0x4f,0xd0,0x4d} };
    IMG(BitmapBuffer) *lock = NULL; __x_ABI_CWindows_CFoundation_CIMemoryBuffer *memory = NULL; __x_ABI_CWindows_CFoundation_CIMemoryBufferReference *held = NULL; VpBytes *bytes = NULL; BYTE *b = NULL; UINT32 n = 0;
    if (bitmap && SUCCEEDED(bitmap->lpVtbl->LockBuffer(bitmap, BitmapBufferAccessMode_Write, &lock)) && lock
        && SUCCEEDED(lock->lpVtbl->QueryInterface(lock, &memory_id, (void **)&memory)) && memory && SUCCEEDED(memory->lpVtbl->CreateReference(memory, &held)) && held
        && SUCCEEDED(held->lpVtbl->QueryInterface(held, &bytes_id, (void **)&bytes)) && bytes && SUCCEEDED(bytes->lpVtbl->GetBuffer(bytes, &b, &n)) && b) SecureZeroMemory(b, n);
    if (bytes) bytes->lpVtbl->unknown.Release((IUnknown *)bytes);
    GO(held); GO(memory); GO(lock);
}
// A string of Windows' own that nobody else reads any more: `get_Text` lends the very one that the result holds.
static void wiped_string(HSTRING s) { UINT32 n = 0; const wchar_t *w = WindowsGetStringRawBuffer(s, &n); if (s && n) SecureZeroMemory((void *)w, n * sizeof *w); WindowsDeleteString(s); }

// One little-endian byte count and UTF-8 text for each line. No partial read.
// Async work receives an owned SoftwareBitmap, never borrowed Blood memory.
uint64_t vp_words(const uint8_t *gray, uint64_t n, uint32_t width, uint32_t height, uint32_t ms, uint32_t limit, uint8_t *out, uint64_t cap) {
    if (!gray || !out || !n || n > UINT32_MAX || n != (uint64_t)width * height || !ms || !limit || cap > INT_MAX) return 0;
    static const IID engine_id = { 0x5bffa85a,0x3384,0x3540,{0x99,0x40,0x69,0x91,0x20,0xd4,0x28,0xa8} },
        bitmap_id = { 0xdf0385db,0x672f,0x4a9d,{0x80,0x6e,0xc2,0x44,0x2f,0x34,0x3e,0x86} },
        buffer_id = { 0x71af914d,0xc10f,0x484b,{0xbc,0x50,0x14,0xbc,0x62,0x3b,0x3a,0x27} },
        access_id = { 0x905a0fef,0xbc53,0x11df,{0x8c,0x49,0x00,0x1e,0x4f,0xc6,0x86,0xda} };
    HRESULT ro = RoInitialize(RO_INIT_MULTITHREADED);
    if (FAILED(ro)) return 0;
    HSTRING_HEADER h; HSTRING s; UINT32 side = 0, count = 0; uint64_t used = 0;
    OCR(OcrEngineStatics) *factory = NULL; OCR(OcrEngine) *engine = NULL; OCR(OcrResult) *result = NULL;
    IMG(SoftwareBitmapStatics) *images = NULL; IMG(SoftwareBitmap) *bitmap = NULL;
    BUF(BufferFactory) *buffers = NULL; BUF(Buffer) *buffer = NULL; VpAccess *access = NULL; BYTE *pixels = NULL;
    __FIAsyncOperation_1_Windows__CMedia__COcr__COcrResult *work = NULL;
    __FIVectorView_1_Windows__CMedia__COcr__COcrLine *lines = NULL;
    bool ok = NAMED(RuntimeClass_Windows_Media_Ocr_OcrEngine)
        && SUCCEEDED(RoGetActivationFactory(s, &engine_id, (void **)&factory)) && factory
        && SUCCEEDED(factory->lpVtbl->get_MaxImageDimension(factory, &side)) && width <= side && height <= side
        && SUCCEEDED(factory->lpVtbl->TryCreateFromUserProfileLanguages(factory, &engine)) && engine
        && NAMED(RuntimeClass_Windows_Graphics_Imaging_SoftwareBitmap)
        && SUCCEEDED(RoGetActivationFactory(s, &bitmap_id, (void **)&images)) && images
        && NAMED(RuntimeClass_Windows_Storage_Streams_Buffer)
        && SUCCEEDED(RoGetActivationFactory(s, &buffer_id, (void **)&buffers)) && buffers
        && SUCCEEDED(buffers->lpVtbl->Create(buffers, (UINT32)n, &buffer)) && buffer
        && SUCCEEDED(buffer->lpVtbl->put_Length(buffer, (UINT32)n))
        && SUCCEEDED(buffer->lpVtbl->QueryInterface(buffer, &access_id, (void **)&access)) && access
        && SUCCEEDED(access->lpVtbl->Buffer(access, &pixels)) && pixels;
    if (ok) {
        memcpy(pixels, gray, n);
        ok = SUCCEEDED(images->lpVtbl->CreateCopyFromBuffer(images, buffer, BitmapPixelFormat_Gray8, width, height, &bitmap)) && bitmap;
        SecureZeroMemory(pixels, n);
    }
    ok = ok && SUCCEEDED(engine->lpVtbl->RecognizeAsync(engine, bitmap, &work)) && work && over(work, ms)
        && SUCCEEDED(work->lpVtbl->GetResults(work, &result)) && result
        && SUCCEEDED(result->lpVtbl->get_Lines(result, &lines)) && lines
        && SUCCEEDED(lines->lpVtbl->get_Size(lines, &count)) && count <= limit;
    for (UINT32 i = 0; ok && i < count; ++i) {
        OCR(OcrLine) *line = NULL; HSTRING word = NULL; UINT32 chars = 0;
        ok = cap - used > 4 && SUCCEEDED(lines->lpVtbl->GetAt(lines, i, &line)) && line && SUCCEEDED(line->lpVtbl->get_Text(line, &word));
        if (ok) {
            const wchar_t *w = WindowsGetStringRawBuffer(word, &chars);
            if (chars) {
                int bytes = w && chars <= INT_MAX ? WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, w, (int)chars,
                    (char *)out + used + 4, (int)(cap - used - 4), NULL, NULL) : 0;
                if (bytes > 0) { memcpy(out + used, &bytes, 4); used += 4 + bytes; } else ok = false;
            }
        }
        wiped_string(word);
        // Each word of the line has a string of its own.
        __FIVectorView_1_Windows__CMedia__COcr__COcrWord *words = NULL; UINT32 many = 0;
        if (line && SUCCEEDED(line->lpVtbl->get_Words(line, &words)) && words && SUCCEEDED(words->lpVtbl->get_Size(words, &many)))
            for (UINT32 k = 0; k < many; ++k) { OCR(OcrWord) *one = NULL; HSTRING t = NULL; if (SUCCEEDED(words->lpVtbl->GetAt(words, k, &one)) && one && SUCCEEDED(one->lpVtbl->get_Text(one, &t))) wiped_string(t); GO(one); }
        GO(words); GO(line);
    }
    wiped_bitmap(bitmap);
    GO(lines); GO(result); GO(work); GO(bitmap);
    if (access) access->lpVtbl->unknown.Release((IUnknown *)access);
    GO(buffer); GO(buffers); GO(images); GO(engine); GO(factory);
    RoUninitialize();
    return ok ? used : 0;
}

// ---- The web: https alone, by Windows' own TLS, trust and proxy. No cookie, no password, no copy kept. Only a whole reply of 200 and at most `most` bytes.
// `headers`: one to a line. `moved`: another https address may be followed.
static wchar_t *wide(const uint8_t *s, uint64_t n) { wchar_t *w = n < 65536 ? calloc((size_t)n + 1u, sizeof(*w)) : NULL; if (w && n && !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)s, (int)n, w, (int)n)) { free(w); w = NULL; } return w; }
static SRWLOCK g_web = SRWLOCK_INIT; static HINTERNET g_asks[8]; static bool g_over;   // the requests under way
static bool asks(HINTERNET q) { bool ok = false; AcquireSRWLockExclusive(&g_web); for (int i = 0; !g_over && !ok && i < 8; i++) if (!g_asks[i]) { g_asks[i] = q; ok = true; } ReleaseSRWLockExclusive(&g_web); return ok; }
// Whether it is still the caller's to close.
static bool asked(HINTERNET q) { bool mine = false; AcquireSRWLockExclusive(&g_web); for (int i = 0; i < 8; i++) if (g_asks[i] == q) { g_asks[i] = NULL; mine = true; } ReleaseSRWLockExclusive(&g_web); return mine; }
// The program ends: what waits for a server gives up at once, and nothing is asked any more.
void vp_stop(void) { AcquireSRWLockExclusive(&g_web); g_over = true; for (int i = 0; i < 8; i++) if (g_asks[i]) { WinHttpCloseHandle(g_asks[i]); g_asks[i] = NULL; } ReleaseSRWLockExclusive(&g_web); }
static LONG g_why;
uint32_t vp_why(void) { return (uint32_t)g_why; }   // of the last page that did not come: Windows' number, or an HTTP status; for the checks
uint64_t vp_web(const uint8_t *url, uint64_t n, const uint8_t *headers, uint64_t hn, uint64_t most, uint32_t moved) {
    wchar_t *u = wide(url, n), *hd = wide(headers, hn), host[256] = L""; uint64_t r = 0, got = 0, cap = 0; uint8_t *b = NULL; HINTERNET s = NULL, c = NULL, q = NULL; ULONGLONG end = GetTickCount64() + 60000;
    URL_COMPONENTS p = { .dwStructSize = sizeof(p), .lpszHostName = host, .dwHostNameLength = 256, .dwUrlPathLength = (DWORD)-1, .dwUserNameLength = (DWORD)-1 };
    bool ok = u && hd && WinHttpCrackUrl(u, 0, 0, &p) && p.nScheme == INTERNET_SCHEME_HTTPS && !p.dwUserNameLength && *host;
    if (ok) { wchar_t *mark = wcschr(u, L'#'); if (mark) *mark = 0; }
    ok = ok && (s = WinHttpOpen(NULL, WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY, WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0)) && WinHttpSetTimeouts(s, 15000, 15000, 15000, 15000) && (c = WinHttpConnect(s, host, p.nPort, 0));
    ok = ok && (q = WinHttpOpenRequest(c, NULL, p.dwUrlPathLength && *p.lpszUrlPath ? p.lpszUrlPath : L"/", NULL, WINHTTP_NO_REFERER, WINHTTP_DEFAULT_ACCEPT_TYPES, WINHTTP_FLAG_SECURE | WINHTTP_FLAG_REFRESH));
    bool open = false; if (q) { ok = open = asks(q); if (!open) WinHttpCloseHandle(q); }
    if (ok) {
        DWORD off = WINHTTP_DISABLE_COOKIES | WINHTTP_DISABLE_AUTHENTICATION | (moved ? 0u : WINHTTP_DISABLE_REDIRECTS), to = WINHTTP_OPTION_REDIRECT_POLICY_DISALLOW_HTTPS_TO_HTTP, k = 0, code = 0, size = sizeof(code), len = 0;
        ok = WinHttpSetOption(q, WINHTTP_OPTION_DISABLE_FEATURE, &off, sizeof(off)) && WinHttpSetOption(q, WINHTTP_OPTION_REDIRECT_POLICY, &to, sizeof(to)) && (!*hd || WinHttpAddRequestHeaders(q, hd, (DWORD)-1, WINHTTP_ADDREQ_FLAG_ADD))
            && WinHttpSendRequest(q, WINHTTP_NO_ADDITIONAL_HEADERS, 0, WINHTTP_NO_REQUEST_DATA, 0, 0, 0) && WinHttpReceiveResponse(q, NULL)
            && WinHttpQueryHeaders(q, WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER, WINHTTP_HEADER_NAME_BY_INDEX, &code, &size, WINHTTP_NO_HEADER_INDEX) && code == 200;
        InterlockedExchange(&g_why, ok ? 0 : code ? (LONG)code : (LONG)GetLastError());
        // How long it says it is: a reply that ends before is not whole.
        size = sizeof(len); bool says = ok && WinHttpQueryHeaders(q, WINHTTP_QUERY_CONTENT_LENGTH | WINHTTP_QUERY_FLAG_NUMBER, WINHTTP_HEADER_NAME_BY_INDEX, &len, &size, WINHTTP_NO_HEADER_INDEX); if (says && len > most) ok = false;
        while (ok) {
            if (cap < got + 65536u) { uint64_t more = cap * 2u + 65536u; uint8_t *x = malloc((size_t)more); if (!x) { ok = false; break; } if (b) memcpy(x, b, (size_t)got); wiped(b, (size_t)cap); b = x; cap = more; }
            if (!WinHttpReadData(q, b + got, 65536, &k)) { ok = false; break; } if (!k) break; got += k; if (got > most || GetTickCount64() > end) ok = false;
        }
        if (says && got != len) ok = false;
    }
    if (ok && b) { uint8_t *x = malloc((size_t)got + 1u); if (x) { memcpy(x, b, (size_t)got); r = given(x, got, 0, 0); } }
    wiped(b, (size_t)cap); if (open && asked(q)) WinHttpCloseHandle(q); if (c) WinHttpCloseHandle(c); if (s) WinHttpCloseHandle(s); free(u); free(hd); return r;
}
