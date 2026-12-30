// Loaded into a scratch copy of the linked program by DYLD_INSERT_LIBRARIES. Its constructor runs before main, calls one function of the
// program with made-up data, single-steps it, and leaves: the program itself never starts. For each instruction of the program that ran it
// writes how often, and a hash of the sequence of (a) the next instruction, (b) the address it loads or stores, (c) the operands of a division.
#include <mach/mach.h>
#include <mach-o/dyld.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <dlfcn.h>
#include <sys/mman.h>
#include <sys/random.h>
#include "mach_excS.h"
typedef unsigned long long u64; typedef unsigned char u8; typedef unsigned int u32;
#define TEXT_MAX (4200000)
static u64 lo,hi,slide; static u32*cnt; static u64*hn,*he,*hd; static u64 steps; static u64 stop_pc; static volatile int active;
static arm_debug_state64_t dbg; static u64 f_cpy,f_move,f_zero,f_set,f_malloc,f_free,f_explicit,f_memcmp;
static long long prev=-1; static char*logp; static u64 logn; static u32*seq; static u64 seqn,seqmax;
// ---- made-up data
static u64 rs; static u64 rnd64(void){ rs+=0x9e3779b97f4a7c15ull; u64 z=rs; z=(z^(z>>30))*0xbf58476d1ce4e5b9ull; z=(z^(z>>27))*0x94d049bb133111ebull; return z^(z>>31);}
static void fill(void*p,size_t n){u8*b=p; for(size_t i=0;i<n;i++) b[i]=(u8)(rnd64()>>13);}
static u64 S; static void pub(u64 k){rs=0x1111*k+7;} static void sec(u64 k){rs=0xABCDEF0123ull*(S+1)+k*0x7777;}
static u64 es;
static int my_getentropy(void*p,size_t n){ u64 s=rs; rs=es; fill(p,n); es=rs; rs=s; return 0;}
// ---- a heap that gives the same addresses in every run
static u8 arena[1u<<28] __attribute__((aligned(16384))); static size_t top; static pthread_t heap_t;
#define heap_on (heap_t&&pthread_self()==heap_t)
static void*my_malloc(size_t n){ if(!heap_on) return malloc(n); n=(n+15)&~15ull; size_t a=top; top+=(n+16+4095)&~4095ull; /* whole pages: one block is a copy of the process's own arguments, whose length the system varies from run to run */ *(size_t*)(arena+a)=n; return arena+a+16;}
static int mine(void*p){return (u8*)p>=arena&&(u8*)p<arena+sizeof arena;}
static void my_free(void*p){ if(p&&!mine(p)) free(p);}
static void*my_calloc(size_t a,size_t b){ if(!heap_on) return calloc(a,b); void*p=my_malloc(a*b); return p;}
static size_t my_size(const void*p){ extern size_t malloc_size(const void*); return mine((void*)p)?*(size_t*)((u8*)p-16):malloc_size(p);}
static void*my_realloc(void*p,size_t n){ if(p&&!mine(p)) return realloc(p,n); void*q=my_malloc(n); if(p){size_t o=my_size(p); memcpy(q,p,o<n?o:n);} return q;}
static int my_pma(void**o,size_t al,size_t n){ if(!heap_on) return posix_memalign(o,al,n); top=(top+al-1)&~(al-1); size_t a=top+al; *(size_t*)(arena+a-16)=n; top=a+((n+15)&~15ull); *o=arena+a; return 0;}
extern size_t malloc_size(const void*);
#define I(a,b) __attribute__((used,section("__DATA,__interpose"))) static struct{const void*r;const void*o;} i_##b={(const void*)a,(const void*)b};
I(my_getentropy,getentropy) I(my_malloc,malloc) I(my_free,free) I(my_calloc,calloc) I(my_realloc,realloc) I(my_size,malloc_size) I(my_pma,posix_memalign)
// ---- stepping
#define MIX(h,v) (h)=((h)^(u64)(v))*0x100000001b3ull+((h)>>29)+1
static u64 img_hi,own_lo,own_hi,odd; static u64 nz(u64 a){ if(a>=own_lo&&a<own_hi) return a-own_lo+(1ull<<40); if(a>=lo&&a<img_hi) return a-lo+(2ull<<40); odd++; return 3ull<<40; }
static u64 reg(arm_thread_state64_t*s,int r){ return r==31?arm_thread_state64_get_sp(*s): r==30?arm_thread_state64_get_lr(*s): r==29?arm_thread_state64_get_fp(*s): s->__x[r]; }
static u64 regz(arm_thread_state64_t*s,int r){ return r==31?0:reg(s,r); }
static void record(arm_thread_state64_t*s,u64 pc){
  u64 i=(pc-lo)>>2; u32 w=*(u32*)pc; cnt[i]++; steps++;
  if(prev>=0) MIX(hn[prev],i); prev=i;
  if(seq&&seqn<seqmax) seq[seqn++]=(u32)i;
  if((w&0x0a000000)==0x08000000 && (w&0x3b000000)!=0x18000000){
    u64 a=reg(s,(w>>5)&31);
    if((w&0x3b200c00)==0x38200800){ int o=(w>>13)&7; u64 m=regz(s,(w>>16)&31); int sz=w>>30; if((w>>26&1)&&(w>>23&1)) sz=4; if(o==2) m=(u32)m; if(o==6) m=(u64)(long long)(int)m; if(w>>12&1) m<<=sz; a+=m; }
    if(getenv("CT_RAW")&&pc-slide==strtoull(getenv("CT_RAW"),0,16)) fprintf(stderr,"raw %llx own %llx-%llx img %llx-%llx\n",a,own_lo,own_hi,lo,img_hi); MIX(he[i],nz(a)); }
  else if((w&0x7fe0f800)==0x1ac00800){ MIX(hd[i],regz(s,(w>>5)&31)); MIX(hd[i],regz(s,(w>>16)&31)); }
}
static void setdbg(thread_t t){ int other=t!=mach_thread_self(); if(other) thread_suspend(t); kern_return_t k=thread_set_state(t,ARM_DEBUG_STATE64,(thread_state_t)&dbg,ARM_DEBUG_STATE64_COUNT); if(other) thread_resume(t); if(k){fprintf(stderr,"dbg %s\n",mach_error_string(k));_exit(9);} }
static thread_t worker;
kern_return_t catch_mach_exception_raise(mach_port_t a,mach_port_t t,mach_port_t c,exception_type_t e,mach_exception_data_t d,mach_msg_type_number_t n){return KERN_FAILURE;}
kern_return_t catch_mach_exception_raise_state_identity(mach_port_t a,mach_port_t t,mach_port_t c,exception_type_t e,mach_exception_data_t d,mach_msg_type_number_t n,int*f,thread_state_t o,mach_msg_type_number_t on,thread_state_t w,mach_msg_type_number_t*wn){return KERN_FAILURE;}
kern_return_t catch_mach_exception_raise_state(mach_port_t p,exception_type_t e,const mach_exception_data_t d,mach_msg_type_number_t n,int*f,const thread_state_t o,mach_msg_type_number_t on,thread_state_t nw,mach_msg_type_number_t*nn){
  arm_thread_state64_t*s=(arm_thread_state64_t*)o; memcpy(nw,o,on*4); *nn=on; u64 pc=arm_thread_state64_get_pc(*s);
  if(e!=EXC_BREAKPOINT){ fprintf(stderr,"exception %d at %llx (+%llx) far %llx lr +%llx steps %llu\n",e,pc,pc-slide,n>1?((u64*)d)[1]:0,(u64)arm_thread_state64_get_lr(*s)-slide,steps); _exit(8); }
  if(!active){ // the program's own brk
    fprintf(stderr,"brk at +%llx\n",pc-slide); _exit(7);}
  static u64 last; if(pc==last){ setdbg(worker); return KERN_SUCCESS; } // the step came before the instruction ran: once more
  if(last){ u32 w=*(u32*)last; int br=(w&0x1c000000)==0x14000000||(w>>21)==0x6a1||(w&0xffc00000)==0xd4000000; if(!br&&pc!=last+4){ fprintf(stderr,"a step was lost at %llx to %llx\n",last,pc); _exit(6);} } last=pc;
  if(pc==stop_pc){ dbg.__mdscr_el1&=~1ull; active=0; setdbg(worker); return KERN_SUCCESS; }
  if(pc>=lo&&pc<hi){ record(s,pc); if(*(u32*)pc>>21==0x6a1){fprintf(stderr,"trap at +%llx\n",pc-slide);_exit(7);} }
  else if(prev>=0){ u64 c=pc; int k=c==f_cpy||c==f_move?3:c==f_zero?2:c==f_set||c==f_explicit?4:c==f_malloc?1:0; if(k){ MIX(he[prev],k==1?s->__x[0]:nz(s->__x[0])); if(k==3) MIX(he[prev],nz(s->__x[1])); if(k==2) MIX(he[prev],s->__x[1]); if(k>=3) MIX(he[prev],s->__x[2]); } if(c==f_memcmp) fprintf(stderr,"NOTE memcmp called from +%llx\n",(u64)arm_thread_state64_get_lr(*s)-slide); MIX(hn[prev],1); prev=-1; }
  setdbg(worker); return KERN_SUCCESS; }
static void*server(void*p){ mach_msg_server(mach_exc_server,4096,*(mach_port_t*)p,0); return 0; }
// ---- calls
struct fn{char n[160];u64 a;}; static struct fn fs[64]; static int nf;
static u64 F(const char*n){ for(int i=0;i<nf;i++) if(!strcmp(fs[i].n,n)) return fs[i].a+slide; fprintf(stderr,"no function %s\n",n); _exit(5);}
__attribute__((used)) u64 ret[2];
__attribute__((naked,noinline)) static void go(u64 f,u64*a,u64 x8){ // a[0..7] registers, a[8..11] stack
  __asm__("stp x29,x30,[sp,#-16]!\n mov x29,sp\n stp x19,x20,[sp,#-16]!\n sub sp,sp,#64\n mov x16,x0\n mov x17,x1\n mov x8,x2\n ldp x9,x10,[x17,#64]\n stp x9,x10,[sp]\n ldp x9,x10,[x17,#80]\n stp x9,x10,[sp,#16]\n"
  "ldp x0,x1,[x17]\n ldp x2,x3,[x17,#16]\n ldp x4,x5,[x17,#32]\n ldp x6,x7,[x17,#48]\n blr x16\n .globl _go_ret\n _go_ret:\n adrp x9,_ret@PAGE\n add x9,x9,_ret@PAGEOFF\n stp x0,x1,[x9]\n add sp,sp,#64\n ldp x19,x20,[sp],#16\n ldp x29,x30,[sp],#16\n ret\n"); }
extern char go_ret[];
static u8 x8buf[65536] __attribute__((aligned(64)));
static void call(int traced,const char*n,int na,u64*a){ u64 b[12]={0}; memcpy(b,a,na*8); memset(x8buf,0,4096); u64 f=F(n);
  if(traced){ prev=-1; stop_pc=(u64)go_ret; active=1; memset(&dbg,0,sizeof dbg); dbg.__mdscr_el1=1; setdbg(mach_thread_self()); }
  go(f,b,(u64)x8buf); if(traced&&active){fprintf(stderr,"still active\n");} }
#define CALL(tr,n,...) do{u64 _a[]={__VA_ARGS__}; call(tr,n,sizeof _a/8,_a);}while(0)
#define P(x) ((u64)(x))
struct sl{void*p;u64 n;};
static void hex(const char*t,void*p,int n){ u64 h=0xcbf29ce484222325ull; for(int i=0;i<n;i++) h=(h^((u8*)p)[i])*0x100000001b3ull; printf("%s %016llx ret %llx %llx\n",t,h,ret[0],ret[1]); }
#include "ops.h"
static void*work(void*o){ worker=mach_thread_self(); static mach_port_t port; mach_port_allocate(mach_task_self(),MACH_PORT_RIGHT_RECEIVE,&port); mach_port_insert_right(mach_task_self(),port,port,MACH_MSG_TYPE_MAKE_SEND);
  kern_return_t k=thread_set_exception_ports(worker,EXC_MASK_BREAKPOINT|EXC_MASK_BAD_ACCESS|EXC_MASK_BAD_INSTRUCTION|EXC_MASK_ARITHMETIC,port,EXCEPTION_STATE|MACH_EXCEPTION_CODES,ARM_THREAD_STATE64); if(k){fprintf(stderr,"port %s\n",mach_error_string(k));_exit(4);}
  pthread_t t; pthread_create(&t,0,server,&port); heap_t=pthread_self(); run(o); heap_t=0; return 0; }
__attribute__((constructor)) static void init(void){ const char*op=getenv("CT_OP"); if(!op) return; { Dl_info di; dladdr(&own_lo,&di); own_lo=P(di.dli_fbase); const struct mach_header_64*h=(void*)own_lo; const struct load_command*c=(void*)(h+1); for(u32 i=0;i<h->ncmds;i++,c=(void*)((u8*)c+c->cmdsize)) if(c->cmd==LC_SEGMENT_64){ const struct segment_command_64*g=(void*)c; if(strcmp(g->segname,"__LINKEDIT")&&own_lo+g->vmaddr+g->vmsize>own_hi) own_hi=own_lo+g->vmaddr+g->vmsize; } } S=strtoull(getenv("CT_SECRET"),0,10); es=0x5555*(S+1);
  const struct mach_header_64*mh=0; for(u32 i=0;i<_dyld_image_count();i++){ const struct mach_header_64*q=(void*)_dyld_get_image_header(i); if(q->filetype==MH_EXECUTE){ mh=q; slide=_dyld_get_image_vmaddr_slide(i);} } u64 n; 
  lo=(u64)mh; { const struct load_command*c=(void*)(mh+1); for(u32 i=0;i<mh->ncmds;i++,c=(void*)((u8*)c+c->cmdsize)) if(c->cmd==LC_SEGMENT_64){ const struct segment_command_64*g=(void*)c; if(strcmp(g->segname,"__PAGEZERO")&&g->vmaddr+g->vmsize+slide>img_hi) img_hi=g->vmaddr+g->vmsize+slide; if(!strcmp(g->segname,"__TEXT")){ const struct section_64*q=(void*)(g+1); for(u32 j=0;j<g->nsects;j++) if(!strcmp(q[j].sectname,"__objc_stubs")||!strcmp(q[j].sectname,"__stubs")||!strcmp(q[j].sectname,"__text")) { u64 e=q[j].addr+q[j].size+slide; if(e>hi) hi=e; } } } }
  n=(hi-lo)>>2; cnt=calloc(n,4); hn=calloc(n,8); he=calloc(n,8); hd=calloc(n,8);
  if(getenv("CT_SEQ")){ seqmax=400000000; seq=mmap(0,seqmax*4,3,MAP_ANON|MAP_PRIVATE,-1,0); }
  FILE*f=fopen(getenv("CT_FN"),"r"); while(nf<64&&fscanf(f,"%159s %llx",fs[nf].n,&fs[nf].a)==2) nf++; fclose(f);
  f_cpy=P(dlsym(RTLD_DEFAULT,"memcpy")); f_move=P(dlsym(RTLD_DEFAULT,"memmove")); f_zero=P(dlsym(RTLD_DEFAULT,"bzero")); f_set=P(dlsym(RTLD_DEFAULT,"memset")); f_explicit=P(dlsym(RTLD_DEFAULT,"memset_s")); f_malloc=P(my_malloc); f_memcmp=P(dlsym(RTLD_DEFAULT,"memcmp"));
  pthread_attr_t at; pthread_attr_init(&at); static u8 stack[1<<24] __attribute__((aligned(16384))); pthread_attr_setstack(&at,stack,sizeof stack); pthread_t t; pthread_create(&t,&at,work,(void*)op); pthread_join(t,0);
  f=fopen(getenv("CT_OUT"),"w"); for(u64 i=0;i<n;i++) if(cnt[i]) fprintf(f,"%llx %u %llx %llx %llx\n",i*4+(lo-slide),cnt[i],hn[i],he[i],hd[i]); fclose(f);
  if(seq){ f=fopen(getenv("CT_SEQ"),"w"); fwrite(seq,4,seqn,f); fclose(f);}
  printf("steps %llu odd %llu\n",steps,odd); fflush(stdout); _exit(0); }
