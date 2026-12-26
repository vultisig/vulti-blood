package wireguard

import (
	"encoding/binary"
	"testing"
	"testing/synctest"
	"time"
)

// TestHostile: what a stranger can send who sees everything and knows the
// public keys. The Blood must not answer, hand anything on, stop, or lose its session.
func TestHostile(t *testing.T) {
	r, b := setup(t)
	kinds := map[string]int{}
	synctest.Test(t, func(t *testing.T) {
		k := newKeys(r)
		w := pair(r, b, k, true, false)
		defer w.close()
		bp, gp := w.p[0].(*bloodParty), w.p[1].(*goParty)
		w.app(0, 100)
		w.wait(time.Second)
		var caught [][]byte // real datagrams for the Blood, heard already
		for i := range *rounds * 2 {
			if i%2000 == 0 {
				if len(w.got[0])+len(w.got[1]) != int(w.ids) {
					t.Fatalf("after %d: the session is broken", i)
				}
				w.app(1, 60)
				for _, f := range w.air {
					if f.to == 0 {
						caught = append(caught, f.d)
					}
				}
				w.wait(time.Second)
				w.app(0, 60)
				w.wait(time.Second)
				w.ok(t, "hostile")
			}
			var d []byte
			what := ""
			switch r.IntN(6) {
			case 0:
				what, d = "noise", randBytes(r, r.IntN(300))
			case 1:
				what, d = "a known kind of any length", randBytes(r, pick(r, r.IntN(200), 32, 64, 92, 148, 1196, 1348, r.IntN(70000)))
				if len(d) >= 4 {
					copy(d, []byte{byte(r.IntN(6)), 0, 0, 0})
				}
			case 2, 3:
				what, d = "a real one again, with changes", append([]byte(nil), caught[r.IntN(len(caught))]...)
				for range r.IntN(4) {
					d[r.IntN(len(d))] ^= byte(1 + r.IntN(255))
				}
				if r.IntN(4) == 0 {
					d = d[:r.IntN(len(d)+1)]
				}
			case 4:
				what, d = "a right mac1 around nonsense", randBytes(r, pick(r, 148, 92))
				d[0], d[1], d[2], d[3] = byte(1+r.IntN(2)), 0, 0, 0
				gp.dev.VNSetMAC1(d, k.pa)
			case 5:
				what, d = "a real index and any counter", append([]byte(nil), caught[r.IntN(len(caught))]...)
				if len(d) >= 16 {
					binary.LittleEndian.PutUint64(d[8:], r.Uint64()>>r.IntN(64))
				}
			}
			kinds[what]++
			before := bp.due
			rep := b.drive(bp.slot, opReceive, bp.ms(), time.Now().UnixNano(), nil, d)
			if len(rep.out)+len(rep.inner) != 0 || !rep.up || rep.next != before {
				t.Fatalf("%d, %s, %d bytes: %d answers, %d inner packets, up %v", i, what, len(d), len(rep.out), len(rep.inner), rep.up)
			}
		}
		w.app(1, 61)
		w.app(0, 61)
		w.wait(time.Second)
		if len(w.got[0])+len(w.got[1]) != int(w.ids) {
			t.Fatal("the session is broken at the end")
		}
	})
	b.wipeAll()
	say("hostile: %d datagrams changed nothing: %v", *rounds*2, kinds)
}
