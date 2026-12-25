#include <stdio.h>
#include <string.h>
#include <stdint.h>
uint64_t heap_left(const uint8_t*,uint64_t);
int main(void){static uint8_t k[32];for(int i=0;i<32;i++)k[i]=i*77+9;heap_left(k,32);heap_left(k,32);FILE*m=fopen("/proc/self/maps","r");char l[512];int n=0;while(fgets(l,512,m)){unsigned long a,b;char p[8];sscanf(l,"%lx-%lx %7s",&a,&b,p);if(p[0]!='r'||p[1]!='w'||strstr(l,"[v"))continue;for(uint8_t*x=(uint8_t*)a;x+32<=(uint8_t*)b;x++)if(x!=k&&!memcmp(x,k,32)){n++;x+=31;printf("copy in %s",strchr(l,'/')?strchr(l,'/'):strchr(l,'[')?strchr(l,'['):"anonymous memory\n");}}printf("%d copies outside the caller\n",n);}
