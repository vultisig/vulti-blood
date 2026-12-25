// vault3's deep copy: paint, run vk3_keys (from_m and the public parts), look for the retire key's P-384 scalar.
// Test key only; prints names, counts and depths, never a byte.
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <time.h>
#define AREA (320*1024)
#define PAD 8192
#define NI __attribute__((noinline))
int64_t vk3_keys(const uint8_t*,uint64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,int64_t,uint8_t*,uint64_t,uint8_t*,uint64_t);
static uint8_t area[AREA],out[3443],used[8],m[32],k[32]; static int64_t rc;
static NI void run(void){rc=vk3_keys(m,32,m,0,k,32,0,out,sizeof out,used,8);}
static NI void paint(void){volatile uint8_t a[AREA+PAD];for(size_t i=0;i<sizeof a;i++)a[i]=0xa5;__asm__ volatile(""::"r"(a):"memory");}
static NI void deeper(void(*f)(void)){volatile uint8_t p[PAD];p[0]=0;__asm__ volatile(""::"r"(p):"memory");f();__asm__ volatile(""::"r"(p):"memory");}
static NI void left_by(void(*f)(void)){volatile uint8_t here=0;const uint8_t*top=(const uint8_t*)&here-PAD;paint();deeper(f);const volatile uint8_t*s=top-AREA+PAD;for(size_t i=0;i<AREA;i++)area[i]=s[i];}
static void look(const char*n,const uint8_t*x,size_t l){size_t w=0,q=0;for(size_t i=0;i+l<=AREA;i++)if(!memcmp(area+i,x,l)){w++;printf("    whole copy %.1f KiB down\n",(AREA-PAD-(double)i)/1024);}
 for(size_t i=0;i+8<=AREA;i++)for(size_t o=0;o+8<=l;o+=8)if(!memcmp(area+i,x+o,8)){q++;break;}printf("  %-28s %zu / %zu\n",n,w,q);}
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e6+t.tv_nsec/1e3;}
static int cmp(const void*a,const void*b){double x=*(double*)a,y=*(double*)b;return (x>y)-(x<y);}
int main(int c,char**v){for(int i=0;i<32;i++){m[i]=i*73+5;k[i]=i*29+3;}k[0]&=0x7f;
 if(c>1){double r[101];for(int i=0;i<101;i++){double t=now();run();r[i]=now()-t;}qsort(r,101,8,cmp);printf("%.2f\n",r[50]);return rc>0?0:5;}
 left_by(run);if(rc!=3443){printf("rc %lld\n",(long long)rc);return 5;}
 uint8_t le[48];for(int i=0;i<48;i++)le[i]=out[47-i];look("retire P-384, limbs",le,48);look("retire P-384, bytes",out,48);
 for(int i=0;i<32;i++)le[i]=out[208-i];look("k, limbs",le,32);look("k, bytes",out+177,32);look("retire ML-DSA seed",out+48,32);look("m",m,32);
 size_t lo=0;while(lo<AREA&&area[lo]==0xa5)lo++;uint64_t h=1469598103934665603ull;for(int i=0;i<3443;i++)h=(h^out[i])*1099511628211ull;
 printf("  touched %zu KiB, out #%016llx\n",(AREA-PAD-lo)/1024,(unsigned long long)h);}
