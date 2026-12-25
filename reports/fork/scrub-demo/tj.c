#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
int64_t vpk_json(const uint8_t*,uint64_t,uint8_t*,uint64_t);int64_t vpk_folds(const uint8_t*,uint64_t,const uint8_t*,uint64_t,uint8_t*,uint64_t);
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e9+t.tv_nsec;}
static uint8_t js[4096],out[65536],l100[200000],dom[300];
static int hx(int c){return c<='9'?c-'0':(c|32)-'a'+10;}
int main(int c,char**v){FILE*f=fopen(v[1],"r");static char l[9000],h[9000],nm[64];size_t jl=0;(void)c;while(fgets(l,sizeof l,f)){sscanf(l,"%63s %8999s",nm,h);if(!strcmp(nm,"json")){jl=strlen(h)/2;for(size_t i=0;i<jl;i++)js[i]=hx(h[2*i])<<4|hx(h[2*i+1]);}}
 double b=1e18;int64_t r=0;for(int k=0;k<400;k++){double t=now();for(int i=0;i<200;i++)r=vpk_json(js,jl,out,sizeof out);t=(now()-t)/200;if(t<b)b=t;}printf("json %.1f ns (rc %ld)",b,(long)r);f=fopen("l.bin","rb");size_t ll=fread(l100,1,sizeof l100,f);f=fopen("d.bin","rb");static uint8_t dm[20000];size_t dl=fread(dm,1,sizeof dm,f);b=1e18;for(int k=0;k<1500;k++){double t=now();r=vpk_folds(l100,ll,dm,dl,out,sizeof out);t=now()-t;if(t<b)b=t;}printf(" folds %.2f us (rc %ld)",b/1e3,(long)r);puts("");return r<=0;}
