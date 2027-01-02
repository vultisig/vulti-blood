// NOT Apple's: what WatchSeam.m uses, from Apple's documentation (Foundation.h here says what that proves).
#pragma once
typedef struct os_log_s *os_log_t;
extern os_log_t const OS_LOG_DEFAULT;
void os_log_info_(os_log_t l, const char *f, ...);
#define os_log_info(l, f, ...) os_log_info_(l, f, __VA_ARGS__)
