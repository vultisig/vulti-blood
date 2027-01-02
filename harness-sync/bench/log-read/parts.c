#include "vy.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <sys/resource.h>
static long faults(void){struct rusage r;getrusage(RUSAGE_SELF,&r);return r.ru_minflt;}
static double now(){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e6+t.tv_nsec/1e3;}
static int cmp(const void*a,const void*b){double x=*(double*)a-*(double*)b;return x<0?-1:x>0;}
void vy_host_psl_domain(void){} void vy_host_merge(void){} void vy_host_random(void){}
int main(){ for(int n=1000;n<=10000;n*=10){ char*b=malloc(40+n*3100L);char*p=b;p+=sprintf(p,"{\"records\":{");
 for(int i=0;i<n;i++){ char id[65]; for(int k=0;k<8;k++)sprintf(id+8*k,"%08x",k?(unsigned)(i*2654435761u+k*40503u*(i+7)):(unsigned)(i*419430u));
  p+=sprintf(p,"%s\"%s\":\"",i?",":"",id); for(int k=0;k<47;k++){memcpy(p,id,64);p+=64;} *p++='"'; }
 p+=sprintf(p,"},\"retired\":{}}"); size_t len=p-b;
 const char*w[]={"doc","doc+held","doc+zeroed","doc+names+map","whole","doc+with_capacity","doc+digits into one","doc+names alone","doc+names+held, list","doc+held by a buffer"};
 for(int part=0;part<10;part++){ double t[31];unsigned long r=0; long f0=faults(); for(int k=0;k<31;k++){double a=now(); r=vy_part(part,(const unsigned char*)b,len); t[k]=now()-a;} qsort(t,31,8,cmp); printf("%d %-22s %8.0f us  (%lu) %ld page faults a run\n",n,w[part],t[15],r,(faults()-f0)/31);} free(b);} }
