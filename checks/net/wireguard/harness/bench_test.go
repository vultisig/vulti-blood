package wireguard

import (
	"flag"
	"testing"
	"time"

	"github.com/tailscale/wireguard-go/device"
)

var doBench = flag.Bool("bench", false, "time the Go side; the Blood side is `wgpeer bench`")

// best is the best time of one f, over 40 rounds of n, as in ../peer/bench.blood.
func best(name string, n int, f func()) {
	least := time.Duration(1 << 62)
	for range 40 {
		from := time.Now()
		for range n {
			f()
		}
		least = min(least, time.Since(from))
	}
	say("%s %d", name, least.Nanoseconds()/int64(n))
}

// TestSpeed times wireguard-go's message functions alone, without its queues, goroutines and
// allocation of buffers: that favours Go a little.
func TestSpeed(t *testing.T) {
	if !*doBench {
		t.Skip()
	}
	k1, k2 := [32]byte{1}, [32]byte{2}
	mk := func(own, other [32]byte) *device.Peer {
		d := device.NewDevice(newTun(), newBind(), quiet)
		must(d.SetPrivateKey(own))
		p, err := d.NewPeer(device.VNPublic(other))
		must(err)
		p.VNRun()
		return p
	}
	a, b := mk(k1, k2), mk(k2, k1)
	da, db := a.VNDevice(), b.VNDevice()
	small, buf := make([]byte, 40), make([]byte, 0, 2000)
	best("handshake", 25, func() {
		b.VNForget()
		m, err := a.VNInitiation()
		must(err)
		if !db.VNAccept(m) {
			t.Fatal("refused")
		}
		m, err = b.VNResponse()
		must(err)
		if !da.VNAccept(m) {
			t.Fatal("refused")
		}
		if _, ok := device.VNOpen(b.VNKeypair(), device.VNSeal(a.VNKeypair(), buf, small)); !ok {
			t.Fatal("refused")
		}
	})
	for _, n := range []struct {
		name string
		n    int
	}{{"64", 64}, {"1280", 1280}, {"1279", 1279}} {
		p := make([]byte, n.n)
		best("seal"+n.name, 500, func() { device.VNSeal(a.VNKeypair(), buf, p) })
		var all [][]byte
		for range 20000 {
			all = append(all, device.VNSeal(a.VNKeypair(), nil, p))
		}
		i := 0
		best("open"+n.name, 500, func() {
			if _, ok := device.VNOpen(b.VNKeypair(), all[i]); !ok {
				t.Fatal("refused")
			}
			i++
		})
	}
}
