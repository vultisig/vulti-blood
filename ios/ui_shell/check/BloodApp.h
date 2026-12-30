#pragma once
// As `blood build --emit-header` writes it for entry.blood; build.sh takes the one it has just made.
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
extern bool blood_ios_close(uint64_t h);
extern uint32_t blood_ios_event(uint64_t h, uint32_t kind, uint32_t mods, int32_t a, int32_t b, uint64_t now, bool still, const uint8_t *text_ptr, size_t text_len);
extern uint64_t blood_ios_open(const uint8_t *begun_ptr, size_t begun_len);
extern int32_t vulti_ios_bell(uint64_t h);
extern void vulti_ios_left(uint64_t h);
extern bool vulti_ios_busy(uint64_t h);
extern bool vulti_ios_can_step_photo(uint64_t h, bool forth);
extern bool vulti_ios_can_find(uint64_t h);
extern bool vulti_ios_gallery_hit(uint64_t h, float x, float y);
extern void vulti_ios_watch_took(void);
extern void vulti_ios_watch_say(const uint8_t *bytes_ptr, size_t bytes_len);
extern void vulti_ios_watch_advertise(const uint8_t *token_ptr, size_t token_len);
extern void vulti_ios_watch_range(uint32_t ask, const uint8_t *theirs_ptr, size_t theirs_len);
extern void vulti_ios_watch_wait(uint64_t ms);
extern int32_t blood_thread_enter(void);
extern void blood_thread_leave(void);
extern int32_t blood_last_trap_code(void);
extern const char *blood_last_trap_msg(void);
extern int32_t blood_cdylib_last_trap(void);
