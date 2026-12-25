/* Linux only (package.blood, `linux`): Apple's two functions that give the
 * sine and the cosine of an angle at once, which gallery/libmf.blood names. On
 * Linux the Rust's own optimised build calls the C library's sincosf and
 * sincos in the same places, so these do. */
#define _GNU_SOURCE
#include <math.h>

struct vb_sincosf { float sin, cos; };
struct vb_sincos { double sin, cos; };

struct vb_sincosf __sincosf_stret(float x) {
    struct vb_sincosf r;
    sincosf(x, &r.sin, &r.cos);
    return r;
}

struct vb_sincos __sincos_stret(double x) {
    struct vb_sincos r;
    sincos(x, &r.sin, &r.cos);
    return r;
}
