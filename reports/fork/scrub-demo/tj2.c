#define main main2
#include "tj.c"
#undef main
int main(int c,char**v){(void)c;FILE*f=fopen(v[1],"r");static char l[9000],h[9000],nm[64];size_t jl=0;while(fgets(l,sizeof l,f)){sscanf(l,"%63s %8999s",nm,h);if(!strcmp(nm,"json")){jl=strlen(h)/2;for(size_t i=0;i<jl;i++)js[i]=hx(h[2*i])<<4|hx(h[2*i+1]);}}for(int i=0;i<2000;i++)vpk_json(js,jl,out,sizeof out);return 0;}
