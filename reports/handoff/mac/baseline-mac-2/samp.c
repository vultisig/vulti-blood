/* samp PID [us, 250] : from outside, until PID ends. A line each step: us since 1970; CPU of the whole process, us, all threads, ended ones too (proc_pid_rusage);
   CPU of its first thread, us, and that thread's state, 1 = running or ready to (proc_pidinfo, PROC_PIDTHREADID64INFO). */
#include <libproc.h>
#include <mach/mach_time.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/proc_info.h>
#include <sys/resource.h>
#include <sys/time.h>
#include <unistd.h>
#include <stdint.h>
#ifndef PROC_PIDLISTTHREADIDS
#define PROC_PIDLISTTHREADIDS 28
#endif
#ifndef PROC_PIDTHREADID64INFO
#define PROC_PIDTHREADID64INFO 15
#endif
int main(int c, char **a) { int p = atoi(a[1]), us = c > 2 ? atoi(a[2]) : 250; mach_timebase_info_data_t b; mach_timebase_info(&b);
  uint64_t ids[512]; uint64_t first = 0; int n = proc_pidinfo(p, PROC_PIDLISTTHREADIDS, 0, ids, sizeof ids);
  if (n < 8) { fprintf(stderr, "no threads of %d\n", p); return 1; }
  first = ids[0]; for (int i = 1; i < n / 8; i++) if (ids[i] < first) first = ids[i];
  struct rusage_info_v4 r; struct proc_threadinfo t; struct timeval w;
  while (!proc_pid_rusage(p, RUSAGE_INFO_V4, (rusage_info_t *)&r)) {
    t.pth_run_state = 0; t.pth_user_time = t.pth_system_time = 0; proc_pidinfo(p, PROC_PIDTHREADID64INFO, first, &t, sizeof t); gettimeofday(&w, 0);
    printf("%lld\t%llu\t%llu\t%d\n", w.tv_sec * 1000000LL + w.tv_usec, (r.ri_user_time + r.ri_system_time) * b.numer / b.denom / 1000, (t.pth_user_time + t.pth_system_time) / 1000, t.pth_run_state == 1);
    usleep(us); }
  return 0; }
