#include <stdint.h>
#include <stdio.h>
#include "masks.h"
int main(void){ int bad=0; for(uint64_t s=1;s<4;s++){ uint64_t o[3]={0}; uint64_t b=mk_run(s*88172645463325252ull,o,3); printf("seed %d: %d compared, %d wrong; masks with a lane set %d, texts found %d\n",(int)s,(int)o[0],(int)b,(int)o[1],(int)o[2]); bad|=b!=0||!o[1]||!o[2]; } return bad; }
