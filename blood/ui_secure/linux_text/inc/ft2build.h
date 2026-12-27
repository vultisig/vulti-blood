// Of FreeType 2 only what the toolkit's Linux text uses; see hb.h. Structs are cut after the last field that is read.
#pragma once
#define FT_FREETYPE_H <ft2build.h>
#define FT_TRUETYPE_TABLES_H <ft2build.h>
typedef int FT_Error, FT_Int; typedef unsigned int FT_UInt; typedef long FT_Long, FT_Pos, FT_Fixed, FT_F26Dot6;
typedef unsigned short FT_UShort; typedef short FT_Short; typedef unsigned long FT_ULong;
typedef struct FT_LibraryRec_ *FT_Library;
typedef struct { FT_Pos x, y; } FT_Vector;
typedef struct { FT_Fixed xx, xy, yx, yy; } FT_Matrix;
typedef struct { void *data; void (*finalizer)(void *); } FT_Generic;
typedef struct { unsigned int rows, width; int pitch; unsigned char *buffer; unsigned short num_grays; unsigned char pixel_mode, palette_mode; void *palette; } FT_Bitmap;
typedef struct { FT_Pos width, height, horiBearingX, horiBearingY, horiAdvance, vertBearingX, vertBearingY, vertAdvance; } FT_Glyph_Metrics;
typedef struct { FT_Short height, width; FT_Pos size, x_ppem, y_ppem; } FT_Bitmap_Size;
typedef struct FT_FaceRec_ *FT_Face;
typedef struct FT_GlyphSlotRec_ { FT_Library library; FT_Face face; struct FT_GlyphSlotRec_ *next; FT_UInt glyph_index; FT_Generic generic; FT_Glyph_Metrics metrics;
    FT_Fixed linearHoriAdvance, linearVertAdvance; FT_Vector advance; int format; FT_Bitmap bitmap; FT_Int bitmap_left, bitmap_top; } *FT_GlyphSlot;
typedef struct { FT_UShort x_ppem, y_ppem; FT_Fixed x_scale, y_scale; FT_Pos ascender, descender, height, max_advance; } FT_Size_Metrics;
typedef struct { FT_Face face; FT_Generic generic; FT_Size_Metrics metrics; } *FT_Size;
struct FT_FaceRec_ { FT_Long num_faces, face_index, face_flags, style_flags, num_glyphs; char *family_name, *style_name; FT_Int num_fixed_sizes; FT_Bitmap_Size *available_sizes;
    FT_Int num_charmaps; void **charmaps; FT_Generic generic; FT_Pos bbox[4]; FT_UShort units_per_EM; FT_Short ascender, descender, height, max_advance_width, max_advance_height,
    underline_position, underline_thickness; FT_GlyphSlot glyph; FT_Size size; };
typedef struct { FT_UShort version; FT_Short xAvgCharWidth; FT_UShort usWeightClass, usWidthClass, fsType; FT_Short sub_super[8], strike[2], sFamilyClass; unsigned char panose[10];
    FT_ULong ulUnicodeRange[4]; signed char achVendID[4]; FT_UShort fsSelection, first, last; FT_Short typo[3]; FT_UShort win[2]; FT_ULong pages[2]; FT_Short sxHeight, sCapHeight; } TT_OS2;
enum { FT_LOAD_DEFAULT = 0, FT_LOAD_TARGET_LIGHT = 1 << 16, FT_RENDER_MODE_NORMAL = 0, FT_PIXEL_MODE_GRAY = 2, FT_SFNT_OS2 = 2 };
FT_Error FT_Init_FreeType(FT_Library *), FT_Done_FreeType(FT_Library), FT_New_Face(FT_Library, const char *, FT_Long, FT_Face *), FT_Done_Face(FT_Face);
FT_Error FT_Set_Char_Size(FT_Face, FT_F26Dot6, FT_F26Dot6, FT_UInt, FT_UInt), FT_Load_Glyph(FT_Face, FT_UInt, int), FT_Render_Glyph(FT_GlyphSlot, int), FT_Select_Size(FT_Face, FT_Int);
FT_UInt FT_Get_Char_Index(FT_Face, FT_ULong); void FT_Set_Transform(FT_Face, FT_Matrix *, FT_Vector *); void *FT_Get_Sfnt_Table(FT_Face, int); FT_Long FT_MulFix(FT_Long, FT_Long);
