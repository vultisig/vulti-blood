static u8 a_[65536],b_[65536],c_[65536],d_[65536],e_[65536],f_[65536],g_[4096] __attribute__((aligned(64)));
static const u8 G256[65]={4,0x6b,0x17,0xd1,0xf2,0xe1,0x2c,0x42,0x47,0xf8,0xbc,0xe6,0xe5,0x63,0xa4,0x40,0xf2,0x77,0x03,0x7d,0x81,0x2d,0xeb,0x33,0xa0,0xf4,0xa1,0x39,0x45,0xd8,0x98,0xc2,0x96,0x4f,0xe3,0x42,0xe2,0xfe,0x1a,0x7f,0x9b,0x8e,0xe7,0xeb,0x4a,0x7c,0x0f,0x9e,0x16,0x2b,0xce,0x33,0x57,0x6b,0x31,0x5e,0xce,0xcb,0xb6,0x40,0x68,0x37,0xbf,0x51,0xf5};
#define SL(v,p,n) v=(struct sl){p,n}
// n coefficients of 12 bits below 3329
static void coef12(u8*o,int n){ for(int i=0;i<n;i+=2){ u32 x=rnd64()%3329,y=rnd64()%3329; *o++=x; *o++=(x>>8)|(y<<4); *o++=y>>4; } }
static void pubkey(void*o,const u8*b,int n){ CALL(0,"p256.decode_key",P(b),n); if(getenv("CT_SHOW")){ for(int i=0;i<12;i++) printf("%016llx ",((u64*)x8buf)[i]); puts(""); } u64*w=(u64*)x8buf; memcpy(o,w+1,72); }
typedef int (*gcmf)(u32,const void*,size_t,const void*,size_t,const void*,size_t,const void*,size_t,void*,void*,size_t);
static void run(const char*o){
  struct sl s1,s2,s3; int is;
#define OP(n) else if(!strcmp(o,n))
  if(0){}
  OP("mlkem-keygen"){ sec(1); fill(a_,32); sec(2); fill(b_,32); SL(s1,c_,1184); SL(s2,d_,2400); CALL(1,"mlkem.keygen",P(a_),32,P(b_),32,P(&s1),P(&s2)); hex("ek",c_,1184); hex("dk",d_,2400); }
  // the secret half s, z and the stored hash change, the public key and the ciphertext do not: always the implicit refusal
  OP("mlkem-decaps"){ pub(1); fill(a_,32); fill(b_,32); SL(s1,c_,1184); SL(s2,d_,2400); CALL(0,"mlkem.keygen",P(a_),32,P(b_),32,P(&s1),P(&s2)); fill(e_,1088); sec(1); coef12(d_,768); fill(d_+2336,64); SL(s3,f_,32); CALL(1,"mlkem.decaps",P(d_),2400,P(e_),1088,P(&s3)); hex("ss",f_,32); }
  // one key, one right ciphertext; odd secrets spoil the stored hash: accepted against refused
  OP("mlkem-accept"){ pub(1); fill(a_,32); fill(b_,32); SL(s1,c_,1184); SL(s2,d_,2400); CALL(0,"mlkem.keygen",P(a_),32,P(b_),32,P(&s1),P(&s2)); fill(g_,32); SL(s1,e_,1088); SL(s2,f_,32); CALL(0,"mlkem.encaps",P(c_),1184,P(g_),32,P(&s1),P(&s2)); hex("right",f_,32); if(S&1){ sec(1); fill(d_+2336,32); } SL(s3,f_,32); CALL(1,"mlkem.decaps",P(d_),2400,P(e_),1088,P(&s3)); hex("ss",f_,32); }
  OP("mlkem-encaps"){ pub(1); fill(a_,32); fill(b_,32); SL(s1,c_,1184); SL(s2,d_,2400); CALL(0,"mlkem.keygen",P(a_),32,P(b_),32,P(&s1),P(&s2)); sec(1); fill(g_,32); SL(s1,e_,1088); SL(s2,f_,32); CALL(1,"mlkem.encaps",P(c_),1184,P(g_),32,P(&s1),P(&s2)); hex("ct",e_,1088); }
  OP("mldsa-keygen"){ sec(1); fill(a_,32); SL(s1,c_,1952); SL(s2,d_,4032); CALL(1,"mldsa.keygen",P(a_),32,P(&s1),P(&s2)); hex("pk",c_,1952); hex("sk",d_,4032); }
  // rho and tr stay, K and the vectors change
  OP("mldsa-sign"){ sec(1); fill(a_,32); SL(s1,c_,1952); SL(s2,d_,4032); CALL(0,"mldsa.keygen",P(a_),32,P(&s1),P(&s2)); pub(1); fill(d_,32); fill(d_+64,64); fill(e_,40); fill(b_,32); SL(s3,f_,3309); CALL(1,"mldsa.sign",P(d_),4032,P(e_),40,P(e_),0,P(b_),32,P(&s3)); hex("sig",f_,3309); }
  OP("p256-sign"){ sec(1); fill(a_,32); a_[0]&=0x7f; pub(1); fill(b_,32); SL(s1,c_,64); CALL(1,"p256.sign_prehash",P(a_),32,P(b_),32,P(&s1)); hex("sig",c_,64);}
  OP("p384-sign"){ sec(1); fill(a_,48); a_[0]&=0x7f; pub(1); fill(b_,48); SL(s1,c_,96); CALL(1,"p384.sign_prehash",P(a_),48,P(b_),48,P(&s1)); hex("sig",c_,96);}
  OP("p256-ecdh"){ sec(1); fill(a_,32); a_[0]&=0x7f; SL(s1,c_,32); CALL(1,"p256.ecdh",P(a_),32,P(G256),65,P(&s1)); hex("x",c_,32);}
  OP("frost-commit"){ sec(1); fill(a_,32); a_[31]&=15; fill(b_,64); CALL(1,"frost.commit",P(a_),P(b_),P(c_)); hex("c",c_,64); }
  OP("frost-sign"){ pub(1); for(int i=0;i<3;i++){ fill(a_,32); fill(b_,64); CALL(0,"frost.commit",P(a_),P(b_),P(c_+100*i)); }
    static u8 sg[2*66]; sg[0]=1; memcpy(sg+2,c_,64); sg[66]=2; memcpy(sg+68,c_+100,64); static u8 key[100]; key[0]=1; key[2]=2; memcpy(key+36,c_+232,32); memcpy(key+68,c_+200,32); fill(e_,50);
    sec(1); fill(key+4,32); key[35]&=15; static u8 no[128]; fill(no,64); no[31]&=15; no[63]&=15; memcpy(no+64,c_,64); CALL(1,"frost.sign",P(no),P(key),P(sg),2,P(e_),50); hex("z",x8buf,40); }
  OP("seal-seal"){ pubkey(g_,G256,65); sec(1); fill(a_,200); pub(2); fill(b_,20); SL(s1,c_,249); CALL(1,"seal.seal",P(g_),P(a_),200,P(b_),20,P(&s1)); hex("sealed",c_,249); }
  // a recipient d G with d made up and fixed; the sender's scalar, the plaintext and so x change
  OP("seal-open"){ pub(3); fill(d_,32); d_[0]&=0x7f; SL(s1,e_,32); CALL(0,"p256.ecdh",P(d_),32,P(G256),65,P(&s1)); u8 q[33]; q[0]=2; memcpy(q+1,e_,32); pubkey(g_,q,33); sec(1); fill(a_,200); SL(s1,c_,249); CALL(0,"seal.seal",P(g_),P(a_),200,P(b_),20,P(&s1));
    SL(s1,f_,32); CALL(0,"p256.ecdh",P(d_),32,P(c_),33,P(&s1)); SL(s2,e_,200); CALL(1,"seal.open_x",P(f_),P(g_),P(c_),249,P(b_),20,P(&s2)); printf("plain right: %d\n",!memcmp(a_,e_,200)); hex("p",e_,200); }
  OP("s384-dkg"){ pub(1); fill(b_,30); CALL(1,"s384.dkg_deal",1,3,P(b_),30); hex("r",&top,8); }
  OP("sed-dkg"){ pub(1); fill(b_,30); CALL(1,"sed.dkg_deal",1,3,P(b_),30); hex("r",&top,8); }
  else if((is=!strncmp(o,"aes-open",8))){ int kl=strstr(o,"128")?16:32, bad=strstr(o,"bad")!=0; sec(1); fill(a_,kl); fill(b_,777); pub(1); fill(c_,12); fill(d_,13); gcmf f=(gcmf)dlsym(RTLD_DEFAULT,"CCCryptorGCMOneshotEncrypt"); if(f(0,a_,kl,c_,12,d_,13,b_,777,e_,e_+777,16)) printf("gcm?\n"); if(bad){ sec(5); fill(e_+777,16);} 
    static u64 by[8]; by[0]=F("empty"); CALL(0,"aes.init",P(f_),P(a_),kl); CALL(1,"aes.open",P(f_),P(c_),12,P(d_),13,P(e_),793,P(by)); printf("ret %llx bytes %llu %llu right %d\n",ret[0],by[1],by[2],by[0]?!memcmp((void*)by[0],b_,777):-1); }
  OP("tls-keys"){ sec(1); fill(a_,32); SL(s1,c_,1184); SL(s2,d_,2400); CALL(1,"tls.hybrid_keys",P(a_),P(&s1),P(&s2)); hex("ek",c_,1184); hex("dk",d_,2400); }
  OP("tls-shared"){ sec(1); fill(a_,32); pub(1); fill(c_,1120); CALL(1,"tls.hybrid_shared",P(a_),P(c_),1120,P(f_)); hex("ss",f_,64); }
  OP("tls-p256"){ sec(1); fill(a_,32); a_[0]&=0x7f; CALL(1,"tls.hs_shared",P(a_),1,P(G256),65,P(f_)); hex("ss",f_,32); }
  OP("tls-x25519"){ sec(1); fill(a_,32); pub(1); fill(c_,32); CALL(1,"tls.hs_shared",P(a_),0,P(c_),32,P(f_)); hex("ss",f_,32); }
  OP("tls-private"){ sec(1); fill(a_,32); CALL(1,"tls.hs_private",P(a_),1,0,P(f_)); hex("k",f_,32); }
  OP("nacl-shared"){ sec(1); fill(a_,32); pub(1); fill(c_,32); CALL(1,"nacl.shared",P(a_),P(c_),P(f_)); hex("k",f_,32); }
  else {fprintf(stderr,"op?\n");_exit(3);} }
