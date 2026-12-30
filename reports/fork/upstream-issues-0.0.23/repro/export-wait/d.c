#include <dirent.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
uint64_t wk_run(uint64_t, uint64_t);
static uint64_t kind;
static void *go(void *a){wk_run(kind,4000);return a;}
static long sw(void){long s=0;DIR*d=opendir("/proc/self/task");struct dirent*e;while((e=readdir(d))){char p[300],l[200];snprintf(p,300,"/proc/self/task/%s/status",e->d_name);FILE*f=fopen(p,"r");if(!f)continue;while(fgets(l,200,f))if(!strncmp(l,"voluntary",9))s+=atol(strchr(l,':')+1);fclose(f);}closedir(d);return s;}
int main(int c,char**v){(void)c;for(kind=0;kind<5;kind++){pthread_t t;pthread_create(&t,0,go,0);usleep(1000000);long a=sw();usleep(2000000);long b=sw();printf("%s: %ld wakings in 2 s\n",(char*[]){"sleep alone","channel","flag","poll queue","channel, timed"}[kind],b-a);pthread_join(t,0);}return 0;}
