// Of HarfBuzz only what the toolkit's Linux text uses, written down by hand for machines that have the library and not
// its headers. For words.c alone: never for a build of the toolkit.
#pragma once
#include <stdint.h>
typedef struct hb_buffer_t hb_buffer_t; typedef struct hb_font_t hb_font_t;
typedef struct { const uint32_t tag, value; unsigned int start, end; } hb_feature_t;
typedef struct { uint32_t codepoint, mask, cluster, var1, var2; } hb_glyph_info_t;
typedef struct { int32_t x_advance, y_advance, x_offset, y_offset; uint32_t var; } hb_glyph_position_t;
hb_buffer_t *hb_buffer_create(void); void hb_buffer_destroy(hb_buffer_t *);
int hb_buffer_allocation_successful(hb_buffer_t *); void hb_buffer_clear_contents(hb_buffer_t *);
int hb_buffer_pre_allocate(hb_buffer_t *, unsigned int);
int hb_buffer_set_length(hb_buffer_t *, unsigned int); void hb_buffer_guess_segment_properties(hb_buffer_t *);
void hb_buffer_add_utf8(hb_buffer_t *, const char *, int, unsigned int, int);
hb_glyph_info_t *hb_buffer_get_glyph_infos(hb_buffer_t *, unsigned int *);
hb_glyph_position_t *hb_buffer_get_glyph_positions(hb_buffer_t *, unsigned int *);
void hb_font_destroy(hb_font_t *); void hb_shape(hb_font_t *, hb_buffer_t *, const hb_feature_t *, unsigned int);
