/* samp PID : the footprint of a program of this user each 50 ms: ms since 1970, MB now, MB most ever. */
#include <libproc.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <sys/resource.h>
#include <unistd.h>
int main(int c, char **a) { int p = atoi(a[1]); struct rusage_info_v4 r; struct timeval t;
  while (!proc_pid_rusage(p, RUSAGE_INFO_V4, (rusage_info_t *)&r)) { gettimeofday(&t, 0); printf("%lld\t%.1f\t%.1f\n", t.tv_sec * 1000LL + t.tv_usec / 1000, r.ri_phys_footprint / 1048576.0, r.ri_lifetime_max_phys_footprint / 1048576.0); fflush(stdout); usleep(50000); } return 0; }
