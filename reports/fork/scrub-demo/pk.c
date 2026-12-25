// passkey: what a call leaves in the registers at its return, and on the dead stack. Test key; prints counts only.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define AREA (512*1024)
#define PAD 8192
#define NI __attribute__((noinline))
extern uint8_t regs[4096]; int64_t cap(uint64_t*); void vpk_json(void); void vpk_assert(void); void vpk_public(void);
static uint8_t js[4096],hash[32],out[65536],area[AREA],key[32],hex[64],limb[32];static uint64_t a[7];static size_t jl;static int64_t rc;
static NI void run(void){rc=cap(a);}
static NI void paint(void){volatile uint8_t p[AREA+PAD];for(size_t i=0;i<sizeof p;i++)p[i]=0xa5;__asm__ volatile(""::"r"(p):"memory");}
static NI void deeper(void){volatile uint8_t p[PAD];p[0]=0;__asm__ volatile(""::"r"(p):"memory");run();__asm__ volatile(""::"r"(p):"memory");}
static NI void left(void){volatile uint8_t here=0;const uint8_t*top=(const uint8_t*)&here-PAD;paint();deeper();const volatile uint8_t*s=top-AREA+PAD;for(size_t i=0;i<AREA;i++)area[i]=s[i];}
static int cov(const uint8_t*h,size_t n,const uint8_t*k,size_t l){uint8_t s[64]={0};int c=0;for(size_t i=0;i+8<=n;i++)for(size_t o=0;o+8<=l;o++)if(!memcmp(h+i,k+o,8))memset(s+o,1,8);for(size_t i=0;i<l;i++)c+=s[i];return c;}
static int hx(int c){return c<='9'?c-'0':(c|32)-'a'+10;}
int main(int c,char**v){FILE*f=fopen(v[1],"r");static char l[9000],h[9000],nm[64];(void)c;while(fgets(l,sizeof l,f)){sscanf(l,"%63s %8999s",nm,h);size_t n=strlen(h)/2;uint8_t*d=!strcmp(nm,"json")?js:hash;if(d==js)jl=n;for(size_t i=0;i<n;i++)d[i]=hx(h[2*i])<<4|hx(h[2*i+1]);}
 char*p=strstr((char*)js,"private_key\":\"")+14;memcpy(hex,p,64);for(int i=0;i<32;i++){key[i]=hx(hex[2*i])<<4|hx(hex[2*i+1]);}for(int i=0;i<32;i++)limb[i]=key[31-i];
 const char*ops[]={"json","assert","cose","json, refused"};
 for(int o=0;o<4;o++){size_t n=jl;if(o==3){js[jl-1]=',';js[jl]='}';n=jl+1;}
  uint64_t A[4][7]={{(uint64_t)js,n,(uint64_t)out,sizeof out,0,0,(uint64_t)vpk_json},{(uint64_t)js,n,(uint64_t)hash,32,(uint64_t)out,sizeof out,(uint64_t)vpk_assert},{0,(uint64_t)js,n,(uint64_t)out,sizeof out,0,(uint64_t)vpk_public},{(uint64_t)js,n,(uint64_t)out,sizeof out,0,0,(uint64_t)vpk_json}};
  memcpy(a,A[o],sizeof a);if(!getenv("COLD"))run();left();
  int lo=0,hi=0,st=0;const uint8_t*K[]={key,hex,limb};size_t L[]={32,64,32};
  static uint8_t low[72+16*32],high[16*32+16*64];memcpy(low,regs,72);for(int i=0;i<16;i++){memcpy(low+72+32*i,regs+128+64*i,32);memcpy(high+32*i,regs+128+64*i+32,32);}memcpy(high+512,regs+128+1024,1024);
  printf("  %-14s %s:",ops[o],rc>0?"answered":rc?"refused ":"trapped ");const char*N[]={"bytes","hex","limbs"};
  for(int k=0;k<3;k++){lo=cov(low,sizeof low,K[k],L[k]);hi=cov(high,sizeof high,K[k],L[k]);st=cov(area,AREA,K[k],L[k]);printf("  %s %d/%d/%d",N[k],lo,hi,st);}printf("\n");}
 puts("  (distinct bytes found: registers any build names / zmm16-31 and upper halves / stack)");}
