// cosign's operations: harness/cosign's `residue` for a C host, all six rows. Test keys only; prints counts, never a secret.
// cs2 DIR OP out FILE     the operation alone, its answer into FILE
// cs2 DIR OP find FILE    one line per needle of FILE: name whole longest different
// cs2 DIR OP time         fastest call in microseconds
// DIR holds the inputs: share other part1 public parts key seed random sealed agreed
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#define AREA (256*1024)
#define PAD 8192
#define NI __attribute__((noinline))
typedef const uint8_t*P;typedef uint64_t U;
int64_t vco_prove_holds(P,U,P,U,P,U,uint8_t*,U,uint8_t*,U);
int64_t vco_enroll_part(P,U,P,U,uint8_t,P,U,uint8_t*,U);
int64_t vco_enroll_finish(uint8_t,P,U,P,U,uint8_t*,U);
int64_t vco_seal_part(P,U,P,U,P,U,uint8_t*,U,uint8_t*,U);
int64_t vco_open_part(U,P,U,P,U,uint8_t*,U);
typedef struct{uint8_t b[65536];size_t n;}F;static F share,other,part1,public,parts,key,seed,random_,sealed,agreed;
static uint8_t out[65536],used[8],area[AREA];static int64_t rc;static char op;static const uint8_t two[2]={1,2};
// The device's answer, worked out beforehand: nothing of the host's own lies on the stack.
int32_t vco_host_ecdh(U c,P p,U pl,uint8_t*x,U xl){(void)c;(void)p;if(pl!=65||xl!=32)return -1;for(int i=0;i<32;i++)((volatile uint8_t*)x)[i]=agreed.b[i];return 0;}
static void rd(const char*d,const char*n,F*f){char p[512];snprintf(p,sizeof p,"%s/%s",d,n);FILE*h=fopen(p,"rb");if(!h){f->n=0;return;}f->n=fread(f->b,1,sizeof f->b,h);fclose(h);}
#define A(f) f.b,f.n
static NI void run(void){switch(op){
 case 'e':rc=vco_enroll_part(A(share),two,2,6,A(seed),out,sizeof out);break;
 case 'h':rc=vco_enroll_part(A(other),two,2,6,A(seed),out,sizeof out);break;
 case 'f':rc=vco_enroll_finish(6,A(public),A(parts),out,sizeof out);break;
 case 's':rc=vco_seal_part(A(part1),A(key),A(random_),out,sizeof out,used,8);break;
 case 'o':rc=vco_open_part(1,A(key),A(sealed),out,sizeof out);break;
 case 'p':rc=vco_prove_holds(A(share),(P)"context",7,A(random_),out,sizeof out,used,8);break;default:exit(4);}}
static NI void paint(void){volatile uint8_t a[AREA+PAD];for(size_t i=0;i<sizeof a;i++)a[i]=0xa5;__asm__ volatile(""::"r"(a):"memory");}
static NI void deeper(void(*f)(void)){volatile uint8_t p[PAD];p[0]=0;__asm__ volatile(""::"r"(p):"memory");f();__asm__ volatile(""::"r"(p):"memory");}
static NI void left_by(void(*f)(void)){volatile uint8_t here=0;const uint8_t*top=(const uint8_t*)&here-PAD;paint();deeper(f);const volatile uint8_t*s=top-AREA+PAD;for(size_t i=0;i<AREA;i++)area[i]=s[i];}
static uint8_t ctl[48];static int keep;
static NI void leave(void){volatile uint8_t a[48];for(int i=0;i<48;i++)a[i]=ctl[i];__asm__ volatile(""::"r"(a):"memory");for(int i=keep;i<48;i++)a[i]=0;}
static uint64_t w8(P p){uint64_t x;memcpy(&x,p,8);return x;}
static void find(P n,size_t l,size_t r[3]){static uint8_t seen[4096];memset(seen,0,l);r[0]=r[1]=r[2]=0;for(size_t i=0;i+l<=AREA;i++)r[0]+=area[i]==n[0]&&!memcmp(area+i,n,l);
 for(size_t i=0;i+8<=AREA;i++){uint64_t h=w8(area+i);if(h==0xa5a5a5a5a5a5a5a5ull)continue;for(size_t a=0;a+8<=l;a++)if(h==w8(n+a)){size_t k=8;while(i+k<AREA&&a+k<l&&area[i+k]==n[a+k])k++;if(k>r[1])r[1]=k;memset(seen+a,1,k);}}
 for(size_t i=0;i<l;i++)r[2]+=seen[i];}
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e6+t.tv_nsec/1e3;}
int main(int c,char**v){if(c<4)return 2;const char*d=v[1];op=v[2][0];size_t r[3];
 rd(d,"share",&share);rd(d,"other",&other);rd(d,"part1",&part1);rd(d,"public",&public);rd(d,"parts",&parts);rd(d,"key",&key);rd(d,"seed",&seed);rd(d,"random",&random_);rd(d,"sealed",&sealed);rd(d,"agreed",&agreed);
 if(!strcmp(v[3],"time")){double b=1e18,e=now()+120000;while(now()<e){double t=now();run();t=now()-t;if(t<b)b=t;}if(rc<=0)return 5;printf("%.2f\n",b);return 0;}
 if(!strcmp(v[3],"out")){run();if(rc<=0){printf("rc %lld\n",(long long)rc);return 5;}FILE*f=fopen(v[4],"wb");fwrite(out,1,rc,f);fclose(f);return 0;}
 for(int i=0;i<48;i++)ctl[i]=(uint8_t)(i*91+17);
 for(int k=0;k<3;k++){keep=k*24;left_by(leave);find(ctl,48,r);if(r[0]!=(k==2)||r[1]!=(size_t)keep||r[2]!=(size_t)keep){printf("CONTROL FAILED %d: %zu %zu %zu\n",keep,r[0],r[1],r[2]);return 9;}}
 run();left_by(run);if(rc<=0)return 5;
 static char nm[128],h[8200];FILE*f=fopen(v[4],"r");while(fscanf(f,"%127s %8199s",nm,h)==2){static uint8_t b[4096];size_t l=strlen(h)/2;for(size_t i=0;i<l;i++){unsigned x;sscanf(h+2*i,"%2x",&x);b[i]=x;}find(b,l,r);printf("%s %zu %zu %zu\n",nm,r[0],r[1],r[2]);}
 fclose(f);return 0;}
