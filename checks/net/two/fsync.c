// gcc -shared -fPIC -O2 -o fsync.so fsync.c; FSYNC_US=5000 LD_PRELOAD=fsync.so: each fsync takes so many us more (parts.py)
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/syscall.h>
static int d=-1; static void w(void){ if(d<0){char*e=getenv("FSYNC_US"); d=e?atoi(e):0;} if(d) usleep(d); }
int fsync(int f){ w(); return syscall(SYS_fsync,f);} int fdatasync(int f){ w(); return syscall(SYS_fdatasync,f);}
