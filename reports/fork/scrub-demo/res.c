// The method of harness-seal/src/bin/secrets.rs `residue`, for a C caller: paint 256 KiB of stack, run one
// operation 8 KiB further down, copy the painted area out, count whole copies and 8-byte words of each needle.
// With "time" as 5th argument it times the operation instead. Test keys only; nothing here prints one.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#define AREA (256*1024)
#define PAD 8192
#define NI __attribute__((noinline))
typedef struct { char name[64]; uint8_t b[4096]; size_t n; } F;
static F in[64], nd[256]; static size_t ni, nn; static uint8_t area[AREA], out[65536], used[8]; static int64_t rc; static const char *op;
static F *g(const char *n){for(size_t i=0;i<ni;i++)if(!strcmp(in[i].name,n))return &in[i];fprintf(stderr,"no input %s\n",n);exit(2);}
static size_t load(const char*p,F*a){FILE*f=fopen(p,"r");static char l[9000],h[9000];size_t n=0;char nm[64];if(!f)exit(3);while(fgets(l,sizeof l,f)){h[0]=0;sscanf(l,"%63s %8999s",nm,h);strcpy(a[n].name,nm);a[n].n=strlen(h)/2;for(size_t i=0;i<a[n].n;i++){unsigned v;sscanf(h+2*i,"%2x",&v);a[n].b[i]=v;}n++;}fclose(f);return n;}
#define A(x) g(x)->b,g(x)->n
#ifdef SEAL
int64_t vs_seal(const uint8_t*,uint64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,uint8_t*,uint64_t,uint8_t*,uint64_t);
int64_t vs_open_secret(const uint8_t*,uint64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,uint8_t*,uint64_t);
int64_t vs_open_shared(const uint8_t*,uint64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,uint8_t*,uint64_t);
int64_t vs_open_x(const uint8_t*,uint64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,uint8_t*,uint64_t);
int64_t vs_public_of_secret(const uint8_t*,uint64_t,uint8_t*,uint64_t);
int64_t vs_random_scalar(const uint8_t*,uint64_t,uint8_t*,uint64_t,uint8_t*,uint64_t);
int64_t vs_deal(const uint8_t*,uint64_t,int64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,uint8_t*,uint64_t,uint8_t*,uint64_t);
int64_t vs_reshare_part(int64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,int64_t,const uint8_t*,uint64_t,const uint8_t*,uint64_t,uint8_t*,uint64_t,uint8_t*,uint64_t);
int64_t vs_sum(const uint8_t*,uint64_t,uint8_t*,uint64_t);
int64_t vs_interpolate(const uint8_t*,uint64_t,uint8_t*,uint64_t);
int32_t vs_host_ecdh(uint64_t c,const uint8_t*p,uint64_t pl,uint8_t*x,uint64_t xl){(void)c;(void)p;(void)pl;(void)x;(void)xl;return -1;}
#define IS(x) (!strcmp(op,x))
static NI void run(void){
 if(IS("seal"))rc=vs_seal(A("pk"),A("aad"),A("plain"),A("random"),out,sizeof out,used,8);
 else if(IS("open_secret"))rc=vs_open_secret(A("sk"),A("aad"),A("sealed"),out,sizeof out);
 else if(IS("open_shared"))rc=vs_open_shared(A("shared"),A("pk"),A("aad"),A("sealed"),out,sizeof out);
 else if(IS("open_x"))rc=vs_open_x(A("x"),A("pk"),A("aad"),A("sealed"),out,sizeof out);
 else if(IS("public_of_secret"))rc=vs_public_of_secret(A("sk"),out,sizeof out);
 else if(IS("random_scalar"))rc=vs_random_scalar(A("random"),out,sizeof out,used,8);
 else if(IS("deal"))rc=vs_deal(A("sk"),2,A("members"),A("random"),out,sizeof out,used,8);
 else if(IS("reshare_part"))rc=vs_reshare_part(1,A("sk"),A("participants"),2,A("members"),A("random"),out,sizeof out,used,8);
 else if(IS("sum"))rc=vs_sum(A("parts"),out,sizeof out);
 else if(IS("interpolate"))rc=vs_interpolate(A("shares"),out,sizeof out);
 else exit(4); }
#else
int64_t vpk_assert(const uint8_t*,uint64_t,const uint8_t*,uint64_t,uint8_t*,uint64_t);
static NI void run(void){ rc=vpk_assert(A("json"),A("hash"),out,sizeof out); }
#endif
static NI void paint(void){volatile uint8_t a[AREA+PAD];for(size_t i=0;i<sizeof a;i++)a[i]=0xa5;__asm__ volatile(""::"r"(a):"memory");}
static NI void deeper(void(*f)(void)){volatile uint8_t p[PAD];p[0]=0;__asm__ volatile(""::"r"(p):"memory");f();__asm__ volatile(""::"r"(p):"memory");}
static NI void left_by(void(*f)(void)){volatile uint8_t here=0;const uint8_t*top=(const uint8_t*)&here-PAD;paint();deeper(f);const volatile uint8_t*s=top-AREA+PAD;for(size_t i=0;i<AREA;i++)area[i]=s[i];}
static uint8_t ctl[32];static int wipeit;
static NI void leave(void){volatile uint8_t a[32];for(int i=0;i<32;i++)a[i]=ctl[i];__asm__ volatile(""::"r"(a):"memory");if(wipeit)for(int i=0;i<32;i++)a[i]=0;}
static void count(const uint8_t*n,size_t l,size_t*w,size_t*q){*w=*q=0;for(size_t i=0;i+l<=AREA;i++)*w+=!memcmp(area+i,n,l);for(size_t i=0;i+8<=AREA;i++)for(size_t o=0;o+8<=l;o+=8)if(!memcmp(area+i,n+o,8)){++*q;break;}}
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e6+t.tv_nsec/1e3;}
static int cmp(const void*a,const void*b){double x=*(double*)a,y=*(double*)b;return (x>y)-(x<y);}
int main(int c,char**v){ // res case needles op [out-file | time]
 ni=load(v[1],in);nn=load(v[2],nd);op=v[3];size_t w,q;
 if(c>4&&!strcmp(v[4],"time")){double r[41],t=now();int n=0;while(now()-t<20000){run();n++;}if(rc<=0)return 5;for(int i=0;i<41;i++){t=now();for(int j=0;j<n;j++)run();r[i]=(now()-t)/n;}qsort(r,41,8,cmp);printf("%s %.3f %.3f\n",op,r[0],r[20]);return 0;}
 for(int i=0;i<32;i++)ctl[i]=(uint8_t)(i*91+17);
 for(wipeit=0;wipeit<2;wipeit++){left_by(leave);count(ctl,32,&w,&q);if((w==0)!=wipeit){printf("CONTROL FAILED %d\n",wipeit);return 9;}}
 if(c>4){run();FILE*f=fopen(v[4],"wb");fwrite(out,1,rc>0?(size_t)rc:0,f);fclose(f);return rc>0?0:5;}
 left_by(run);size_t any=0;
 if(rc<=0){printf("%s REFUSED rc=%lld\n",op,(long long)rc);return 5;}
 uint64_t h=1469598103934665603ull;for(int64_t i=0;i<rc;i++)h=(h^out[i])*1099511628211ull;
 for(size_t i=0;i<nn;i++){if(strncmp(nd[i].name,op,strlen(op))||nd[i].name[strlen(op)]!='/')continue;count(nd[i].b,nd[i].n,&w,&q);if(q){printf("  %-44s %zu / %zu\n",nd[i].name,w,q);any++;}}
 printf("%s: %zu forms found, out #%016llx\n",op,any,(unsigned long long)h);return 0;}
