// Blood's std chooses the layout of `struct stat` and of epoll's events by uname(2)'s machine. An x86-64 emulator that translates arm64 code
// names itself there, and every file then reads as no file. The layouts are the ones this library was compiled for, so it says that.
// A phone says the same by itself. To go when std asks the target (told to the fork's session).
#include <string.h>
#include <sys/syscall.h>
#include <sys/utsname.h>
#include <unistd.h>
__attribute__((visibility("hidden"))) int uname(struct utsname *n) {
    long r = syscall(SYS_uname, n);
#if defined(__aarch64__)
    if (r == 0) strcpy(n->machine, "aarch64");
#endif
    return (int)r;
}
