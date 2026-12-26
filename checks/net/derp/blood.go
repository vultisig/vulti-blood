package main

/*
#cgo LDFLAGS: -lvd_derp -lm -lpthread -ldl
#include <stddef.h>
#include <stdint.h>
int64_t vn_hsalsa20(const uint8_t*, size_t, const uint8_t*, size_t, uint8_t*, size_t);
int64_t vn_salsa20(const uint8_t*, size_t, const uint8_t*, size_t, uint64_t, uint8_t*, size_t);
int64_t vn_box_shared(const uint8_t*, size_t, const uint8_t*, size_t, uint8_t*, size_t);
int64_t vn_box_seal(const uint8_t*, size_t, const uint8_t*, size_t, const uint8_t*, size_t, uint8_t*, size_t);
int64_t vn_box_open(const uint8_t*, size_t, const uint8_t*, size_t, const uint8_t*, size_t, uint8_t*, size_t);
int64_t vd_run(const uint8_t*, size_t, const uint8_t*, size_t, const uint8_t*, size_t, const uint8_t*, size_t, const uint8_t*, size_t, uint8_t*, size_t);
int32_t blood_last_trap_code(void);
// The call and the trap code on one thread, in one crossing.
static int64_t hs(const uint8_t*k,const uint8_t*i,uint8_t*o,int32_t*t){int64_t r=vn_hsalsa20(k,32,i,16,o,32);*t=blood_last_trap_code();return r;}
static int64_t sa(const uint8_t*k,const uint8_t*i,uint64_t c,uint8_t*o,size_t n,int32_t*t){int64_t r=vn_salsa20(k,32,i,8,c,o,n);*t=blood_last_trap_code();return r;}
static int64_t sh(const uint8_t*k,const uint8_t*p,uint8_t*o,int32_t*t){int64_t r=vn_box_shared(k,32,p,32,o,32);*t=blood_last_trap_code();return r;}
static int64_t se(const uint8_t*k,const uint8_t*n,const uint8_t*p,size_t l,uint8_t*o,size_t m,int32_t*t){int64_t r=vn_box_seal(k,32,n,24,p,l,o,m);*t=blood_last_trap_code();return r;}
static int64_t op(const uint8_t*k,const uint8_t*n,const uint8_t*p,size_t l,uint8_t*o,size_t m,int32_t*t){int64_t r=vn_box_open(k,32,n,24,p,l,o,m);*t=blood_last_trap_code();return r;}
static int64_t ru(const uint8_t*h,size_t hl,const uint8_t*k,const uint8_t*a,size_t al,const uint8_t*n,const uint8_t*s,size_t sl,uint8_t*o,size_t ol,int32_t*t){int64_t r=vd_run(h,hl,k,32,a,al,n,24,s,sl,o,ol);*t=blood_last_trap_code();return r;}
*/
import "C"

import (
	"encoding/binary"
	"unsafe"
)

// crossing is what every call here costs before Blood begins.
func crossing() { C.blood_last_trap_code() }

func p(b []byte) *C.uint8_t {
	if len(b) == 0 {
		return nil
	}
	return (*C.uint8_t)(unsafe.Pointer(&b[0]))
}

func n(b []byte) C.size_t { return C.size_t(len(b)) }

func done(r C.int64_t, t C.int32_t) int64 {
	if t != 0 || r == -2 || r == 0 {
		wrong("trap %d, result %d", int(t), int64(r))
	}
	return int64(r)
}

func bHSalsa20(key, in, out []byte) { var t C.int32_t; done(C.hs(p(key), p(in), p(out), &t), t) }
func bSalsa20(key, nonce []byte, at uint64, out []byte) {
	var t C.int32_t
	done(C.sa(p(key), p(nonce), C.uint64_t(at), p(out), n(out), &t), t)
}
func bShared(private, public, out []byte) bool {
	var t C.int32_t
	return done(C.sh(p(private), p(public), p(out), &t), t) == 1
}
func bSeal(key, nonce, plain, out []byte) {
	var t C.int32_t
	done(C.se(p(key), p(nonce), p(plain), n(plain), p(out), n(out), &t), t)
}
func bOpen(key, nonce, sealed, out []byte) bool {
	var t C.int32_t
	return done(C.op(p(key), p(nonce), p(sealed), n(sealed), p(out), n(out), &t), t) == 1
}

// ran is what the Blood client did with a script.
type ran struct {
	code, failed uint32
	sent         []byte
	events       []byte // as derp/seam.blood writes them
}

func bRun(host string, private []byte, app string, nonce, script, room []byte) ran {
	var t C.int32_t
	r := C.ru(p([]byte(host)), C.size_t(len(host)), p(private), p([]byte(app)), C.size_t(len(app)), p(nonce), p(script), n(script), p(room), n(room), &t)
	if done(r, t) < 12 {
		wrong("no answer from the client")
		return ran{}
	}
	b := room[:r]
	k := binary.BigEndian.Uint32(b[8:])
	return ran{binary.BigEndian.Uint32(b), binary.BigEndian.Uint32(b[4:]), b[12 : 12+k], b[12+k:]}
}

// op adds a record to a script for bRun.
func op(script []byte, kind byte, body ...[]byte) []byte {
	l := 0
	for _, b := range body {
		l += len(b)
	}
	script = binary.BigEndian.AppendUint32(append(script, kind), uint32(l))
	for _, b := range body {
		script = append(script, b...)
	}
	return script
}
