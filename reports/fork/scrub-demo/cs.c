// cosign prove_holds: harness-cosign's `residue` for a C host. Test keys only; prints counts, never a secret.
// cs share.json random.bin out.json              the operation alone
// cs share.json random.bin needles               one line per needle: name whole longest different
// cs share.json random.bin - time
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#define AREA (256*1024)
#define PAD 8192
#define NI __attribute__((noinline))
typedef const uint8_t*P;
int64_t vco_prove_holds(P,uint64_t,P,uint64_t,P,uint64_t,uint8_t*,uint64_t,uint8_t*,uint64_t);
int32_t vco_host_ecdh(uint64_t c,P p,uint64_t pl,uint8_t*x,uint64_t xl){(void)c;(void)p;(void)pl;(void)x;(void)xl;return -1;}
static uint8_t sh[65536],rn[4096],out[65536],used[8],area[AREA];static size_t sl,rl;static int64_t rc;
static size_t rd(const char*p,uint8_t*b,size_t n){FILE*f=fopen(p,"rb");if(!f)exit(3);n=fread(b,1,n,f);fclose(f);return n;}
static NI void run(void){rc=vco_prove_holds(sh,sl,(P)"context",7,rn,rl,out,sizeof out,used,8);}
static NI void paint(void){volatile uint8_t a[AREA+PAD];for(size_t i=0;i<sizeof a;i++)a[i]=0xa5;__asm__ volatile(""::"r"(a):"memory");}
static NI void deeper(void(*f)(void)){volatile uint8_t p[PAD];p[0]=0;__asm__ volatile(""::"r"(p):"memory");f();__asm__ volatile(""::"r"(p):"memory");}
static NI void left_by(void(*f)(void)){volatile uint8_t here=0;const uint8_t*top=(const uint8_t*)&here-PAD;paint();deeper(f);const volatile uint8_t*s=top-AREA+PAD;for(size_t i=0;i<AREA;i++)area[i]=s[i];}
static uint8_t ctl[48];static int keep;
static NI void leave(void){volatile uint8_t a[48];for(int i=0;i<48;i++)a[i]=ctl[i];__asm__ volatile(""::"r"(a):"memory");for(int i=keep;i<48;i++)a[i]=0;}
static void find(P n,size_t l,size_t r[3]){uint8_t seen[256]={0};r[0]=r[1]=r[2]=0;for(size_t i=0;i+l<=AREA;i++)r[0]+=!memcmp(area+i,n,l);
 for(size_t i=0;i+8<=AREA;i++)for(size_t a=0;a+8<=l;a++)if(!memcmp(area+i,n+a,8)){size_t k=8;while(i+k<AREA&&a+k<l&&area[i+k]==n[a+k])k++;if(k>r[1])r[1]=k;memset(seen+a,1,k);}
 for(size_t i=0;i<l;i++)r[2]+=seen[i];}
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e6+t.tv_nsec/1e3;}
int main(int c,char**v){sl=rd(v[1],sh,sizeof sh);rl=rd(v[2],rn,sizeof rn);size_t r[3];
 if(c>4){double b=1e18;for(int i=0;i<300;i++){double t=now();run();t=now()-t;if(t<b)b=t;}if(rc<=0)return 5;printf("%.2f\n",b);return 0;}
 if(strstr(v[3],"out")){run();if(rc<=0){printf("rc %lld\n",(long long)rc);return 5;}FILE*f=fopen(v[3],"wb");fwrite(out,1,rc,f);fclose(f);return 0;}
 for(int i=0;i<48;i++)ctl[i]=(uint8_t)(i*91+17);
 for(int k=0;k<3;k++){keep=k*24;left_by(leave);find(ctl,48,r);if(r[0]!=(k==2)||r[1]!=(size_t)keep||r[2]!=(size_t)keep){printf("CONTROL FAILED %d: %zu %zu %zu\n",keep,r[0],r[1],r[2]);return 9;}}
 run();left_by(run);if(rc<=0)return 5;
 FILE*f=fopen(v[3],"r");char nm[64],h[600];while(fscanf(f,"%63s %599s",nm,h)==2){uint8_t b[256];size_t l=strlen(h)/2;for(size_t i=0;i<l;i++){unsigned x;sscanf(h+2*i,"%2x",&x);b[i]=x;}find(b,l,r);printf("%s %zu %zu %zu\n",nm,r[0],r[1],r[2]);}
 fclose(f);return 0;}
