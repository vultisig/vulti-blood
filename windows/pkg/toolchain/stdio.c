// The printf and scanf names, which in the UCRT are inline functions over these. One object for each (crt.sh), or one that C beside it brought with it is there twice.
#include <stdarg.h>
#include <stddef.h>
typedef struct FILE FILE; typedef unsigned long long u64;
FILE *__acrt_iob_func(unsigned); int __stdio_common_vfprintf(u64, FILE *, const char *, void *, va_list);
int __stdio_common_vsprintf(u64, char *, size_t, const char *, void *, va_list); int __stdio_common_vsscanf(u64, const char *, size_t, const char *, void *, va_list);
int vfprintf(FILE *f, const char *s, va_list a);
#ifdef F_vfprintf
int vfprintf(FILE *f, const char *s, va_list a) { return __stdio_common_vfprintf(0, f, s, 0, a); }
#endif
int vsnprintf(char *b, size_t n, const char *s, va_list a);
#ifdef F_vsnprintf
int vsnprintf(char *b, size_t n, const char *s, va_list a) { int r = __stdio_common_vsprintf(2, b, n, s, 0, a); return r < 0 ? -1 : r; }
#endif
int vsprintf(char *b, const char *s, va_list a);
#ifdef F_vsprintf
int vsprintf(char *b, const char *s, va_list a) { int r = __stdio_common_vsprintf(1, b, (size_t)-1, s, 0, a); return r < 0 ? -1 : r; }
#endif
#define P(e) va_list a; va_start(a, s); int r = e; va_end(a); return r
int printf(const char *s, ...);
#ifdef F_printf
int printf(const char *s, ...) { P(vfprintf(__acrt_iob_func(1), s, a)); }
#endif
int fprintf(FILE *f, const char *s, ...);
#ifdef F_fprintf
int fprintf(FILE *f, const char *s, ...) { P(vfprintf(f, s, a)); }
#endif
int snprintf(char *b, size_t n, const char *s, ...);
#ifdef F_snprintf
int snprintf(char *b, size_t n, const char *s, ...) { P(vsnprintf(b, n, s, a)); }
#endif
int sprintf(char *b, const char *s, ...);
#ifdef F_sprintf
int sprintf(char *b, const char *s, ...) { P(vsprintf(b, s, a)); }
#endif
int sscanf(const char *b, const char *s, ...);
#ifdef F_sscanf
int sscanf(const char *b, const char *s, ...) { P(__stdio_common_vsscanf(0, b, (size_t)-1, s, 0, a)); }
#endif
