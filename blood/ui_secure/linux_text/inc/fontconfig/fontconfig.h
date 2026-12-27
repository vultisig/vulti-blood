// Of Fontconfig only what the toolkit's Linux text uses; see hb.h.
#pragma once
typedef unsigned char FcChar8; typedef struct FcPattern_ FcPattern;
typedef enum { FcResultMatch, FcResultNoMatch } FcResult;
enum { FcMatchPattern, FC_WEIGHT_LIGHT = 50, FC_WEIGHT_REGULAR = 80, FC_WEIGHT_MEDIUM = 100, FC_WEIGHT_SEMIBOLD = 180, FC_WEIGHT_BOLD = 200 };
#define FC_FAMILY "family"
#define FC_WEIGHT "weight"
#define FC_SLANT "slant"
#define FC_SLANT_ROMAN 0
#define FC_SLANT_ITALIC 100
#define FC_FILE "file"
#define FC_INDEX "index"
#define FC_POSTSCRIPT_NAME "postscriptname"
int FcInit(void); FcPattern *FcPatternCreate(void); void FcPatternDestroy(FcPattern *), FcDefaultSubstitute(FcPattern *);
int FcPatternAddString(FcPattern *, const char *, const FcChar8 *), FcPatternAddInteger(FcPattern *, const char *, int), FcConfigSubstitute(void *, FcPattern *, int);
FcPattern *FcFontMatch(void *, FcPattern *, FcResult *); FcResult FcPatternGetString(const FcPattern *, const char *, int, FcChar8 **), FcPatternGetInteger(const FcPattern *, const char *, int, int *);
