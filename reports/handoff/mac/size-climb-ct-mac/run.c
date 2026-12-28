#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <sys/resource.h>
extern char**environ;
// run <dylib> <program>: the dylib in, no address randomisation, lowest priority. Refuses without the dylib: the program must never start itself.
int main(int c,char**v){ FILE*f=fopen(v[1],"r"); if(!f||!getenv("CT_OP")) return 98; fclose(f); setpriority(PRIO_PROCESS,0,19); setenv("DYLD_INSERT_LIBRARIES",v[1],1); posix_spawnattr_t a; posix_spawnattr_init(&a); posix_spawnattr_setflags(&a,0x0100); pid_t p; int s; if(posix_spawn(&p,v[2],0,&a,v+2,environ)) return 99; waitpid(p,&s,0); return WIFEXITED(s)?WEXITSTATUS(s):100+WTERMSIG(s); }
