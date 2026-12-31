#pragma once
long lrint(double); double floor(double); double ceil(double); double round(double); double fabs(double); float fabsf(float); double hypot(double, double); float floorf(float); float ceilf(float); float fminf(float, float); float fmaxf(float, float); float roundf(float);
#define isfinite(x) __builtin_isfinite(x)
