// In the C library as `_hypotf`; Microsoft's math.h has the other name as this same line.
__declspec(dllimport) float __cdecl _hypotf(float, float);
float hypotf(float x, float y) { return _hypotf(x, y); }
