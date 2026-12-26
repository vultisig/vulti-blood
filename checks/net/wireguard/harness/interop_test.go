package wireguard

import (
	"math/rand/v2"
	"runtime"
	"testing"
	"testing/synctest"
	"time"

	"github.com/tailscale/wireguard-go/device"
)

// The device here is wireguard-go's whole own, with its goroutines and
// timers, on testing/synctest's clock: 120 s for a rekey pass in no time.

type keys struct{ a, b, pa, pb, psk [32]byte }

func newKeys(r *rand.Rand) keys {
	k := keys{a: randKey(r), b: randKey(r), psk: randKey(r)}
	k.pa, k.pb = device.VNPublic(k.a), device.VNPublic(k.b)
	return k
}

// pair makes the Blood side 0 and Go's device side 1, or as said.
func pair(r *rand.Rand, b *blood, k keys, blood0, blood1 bool) *world {
	start := time.Now()
	mk := func(isBlood bool, own, other [32]byte) party {
		if isBlood {
			return newBlood(b, start, own, other, k.psk)
		}
		return newGo(own, other, k.psk, false)
	}
	return newWorld(r, start, mk(blood0, k.a, k.pb), mk(blood1, k.b, k.pa))
}

func (w *world) ok(t *testing.T, what string) {
	t.Helper()
	if w.fail != "" {
		t.Fatalf("%s: %s", what, w.fail)
	}
}

// TestPerfect: every size both ways, and nothing is lost, through several
// rekeys. first is who speaks first, so who makes the keys.
func TestPerfect(t *testing.T) {
	r, b := setup(t)
	for first := range 2 {
		synctest.Test(t, func(t *testing.T) {
			w := pair(r, b, newKeys(r), true, false)
			defer w.close()
			w.app(first, 100)
			w.wait(time.Second)
			for size := 20; size <= 1280; size++ {
				w.app(first, size)
				w.app(1-first, size)
				w.wait(time.Duration(r.IntN(1000)) * time.Millisecond)
			}
			w.wait(30 * time.Second)
			w.ok(t, "perfect network")
			if len(w.got[0])+len(w.got[1]) != 2523 {
				t.Fatalf("%d and %d of 2523 arrived", len(w.got[0]), len(w.got[1]))
			}
			who := []string{"Blood", "Go"}[first]
			if w.kinds[first][1] < 5 || w.kinds[first][1] != w.kinds[1-first][2] || w.kinds[1-first][1] != 0 {
				t.Fatalf("handshakes: %v", w.kinds)
			}
			say("perfect network, %s first: 2523 packets of 20 to 1280 bytes, all there, over %d handshakes in %.0f s of its time", who, w.kinds[first][1], time.Since(w.start).Seconds())
		})
	}
	b.wipeAll()
}

// TestBad: loss, copies, delay out of order, damage and junk.
func TestBad(t *testing.T) {
	r, b := setup(t)
	n := *rounds / 4
	for first := range 2 {
		synctest.Test(t, func(t *testing.T) {
			w := pair(r, b, newKeys(r), true, false)
			defer w.close()
			w.drop, w.dup, w.corrupt, w.junk = 50, 50, 50, 30
			w.delay = func() time.Duration { return time.Duration(1+r.IntN(400)) * time.Millisecond }
			w.app(first, 100)
			for range n {
				w.app(r.IntN(2), 20+r.IntN(1261))
				d := time.Duration(r.IntN(200)) * time.Millisecond
				if r.IntN(200) == 0 {
					d = time.Duration(r.IntN(300)) * time.Second
				}
				w.wait(d)
			}
			w.ok(t, "bad network")
			// Well again. A side may still hold keys the other has lost: its first packet is gone, and its
			// new handshake comes 15 s later (no retransmission in WireGuard). After that all is well.
			w.drop, w.dup, w.corrupt, w.junk = 0, 0, 0, 0
			for range 2 {
				w.app(0, 77)
				w.wait(25 * time.Second)
				w.app(1, 78)
				w.wait(25 * time.Second)
			}
			w.ok(t, "after the bad network")
			if !w.got[1][w.ids-1] || !w.got[0][w.ids] {
				t.Fatal("the network is well again, the tunnel is not")
			}
			total := len(w.got[0]) + len(w.got[1])
			if total < n*6/10 {
				t.Fatalf("only %d of %d arrived", total, n)
			}
			say("bad network, %s first: %d of %d packets, none twice, none wrong; %d datagrams lost, %d doubled, %d damaged; first messages: Blood %d, Go %d",
				[]string{"Blood", "Go"}[first], total, n+5, w.lost, w.duped, w.broken, w.kinds[0][1], w.kinds[1][1])
		})
	}
	b.wipeAll()
}

// TestBothAsk: each sends its first packet before hearing of the other's. Both then answer and give up
// their own handshake, and a timer of one begins it again. When the answers went out later than that
// timer's jitter, the 5 s rule stops it and nothing happens until there is something more to send: in
// wireguard-go too, so the same is run between two of Go's.
func TestBothAsk(t *testing.T) {
	r, b := setup(t)
	n := max(200, *rounds/20)
	for _, blood := range []bool{true, false} {
		longest, stuck := time.Duration(0), 0
		for range n {
			synctest.Test(t, func(t *testing.T) {
				w := pair(r, b, newKeys(r), blood, false)
				defer w.close()
				w.delay = func() time.Duration { return 20 * time.Millisecond }
				w.app(0, 100)
				w.app(1, 100)
				for len(w.got[0])+len(w.got[1]) < 2 && time.Since(w.start) < 60*time.Second {
					w.wait(50 * time.Millisecond)
				}
				if len(w.got[0])+len(w.got[1]) == 2 {
					longest = max(longest, time.Since(w.start))
				} else {
					stuck++
				}
				w.app(0, 100)
				w.wait(12 * time.Second)
				w.app(1, 100)
				w.wait(12 * time.Second)
				w.ok(t, "both ask")
				if len(w.got[0])+len(w.got[1]) != 4 {
					t.Fatalf("packets missing: %v", w.kinds)
				}
			})
			b.wipeAll()
		}
		if stuck > n/10 {
			t.Fatalf("%d of %d waited for the next packet", stuck, n)
		}
		say("both ask at once, %s: %d of %d settled by themselves, the longest took %.1f s; %d with the next packet",
			map[bool]string{true: "Blood and Go", false: "Go and Go"}[blood], n-stuck, n, longest.Seconds(), stuck)
	}
}

// TestWrongKeys: with another pre-shared key or another static key nothing
// goes through, whoever asks, and a right one works beside it.
func TestWrongKeys(t *testing.T) {
	r, b := setup(t)
	cases := 0
	for _, wrong := range []string{"none", "pre-shared key", "a's private key", "b's private key", "one bit"} {
		for first := range 2 {
			synctest.Test(t, func(t *testing.T) {
				k := newKeys(r)
				bk := k // what the Blood is told
				switch wrong {
				case "pre-shared key":
					bk.psk = randKey(r)
				case "a's private key":
					bk.a = randKey(r)
				case "b's private key":
					bk.pb = device.VNPublic(randKey(r))
				case "one bit":
					bk.psk[r.IntN(32)] ^= 1 << r.IntN(8)
				}
				start := time.Now()
				bp := newBlood(b, start, bk.a, bk.pb, bk.psk)
				w := newWorld(r, start, bp, newGo(k.b, k.pa, k.psk, false))
				defer w.close()
				w.app(first, 100)
				w.wait(12 * time.Second)
				w.ok(t, wrong)
				through := len(w.got[0]) + len(w.got[1])
				if (wrong == "none") != (through == 1) || wrong != "none" && bp.up {
					t.Fatalf("%s, first %d: %d packets through", wrong, first, through)
				}
				cases++
			})
		}
	}
	b.wipeAll()
	say("wrong keys: %d cases, only the right ones work", cases)
}

// TestCookie: a real device under load answers with a cookie, and takes the
// Blood's next first message because of its mac2.
func TestCookie(t *testing.T) {
	r, b := setup(t)
	synctest.Test(t, func(t *testing.T) {
		w := pair(r, b, newKeys(r), true, false)
		defer w.close()
		w.p[1].(*goParty).dev.VNUnderLoad(30 * time.Second)
		w.app(0, 100)
		w.wait(20 * time.Second)
		w.ok(t, "cookie")
		if w.kinds[1][3] == 0 || w.kinds[1][2] == 0 || len(w.got[1]) != 1 {
			t.Fatalf("cookies and answers from Go: %v", w.kinds[1])
		}
		say("under load: Go sent %d cookie reply, then answered the message with mac2", w.kinds[1][3])
	})
	b.wipeAll()
}

// TestHybrid: a device set to Tailscale's ML-KEM handshake is not understood, and harms nothing.
func TestHybrid(t *testing.T) {
	r, b := setup(t)
	synctest.Test(t, func(t *testing.T) {
		k := newKeys(r)
		start := time.Now()
		w := newWorld(r, start, newBlood(b, start, k.a, k.pb, k.psk), newGo(k.b, k.pa, k.psk, true))
		defer w.close()
		w.app(1, 100)
		w.wait(12 * time.Second)
		w.ok(t, "hybrid")
		if len(w.got[0]) != 0 || w.kinds[0] != [5]int{} || w.kinds[1][1] < 2 {
			t.Fatalf("%v", w.kinds)
		}
		say("ML-KEM: %d first messages of %d bytes ignored", w.kinds[1][1], w.trace[0].size)
	})
	b.wipeAll()
}

// TestSilence: nobody answers. Both try as often, as far apart, and stop.
func TestSilence(t *testing.T) {
	r, b := setup(t)
	var tries [2]int
	for who := range 2 {
		synctest.Test(t, func(t *testing.T) {
			w := pair(r, b, newKeys(r), true, false)
			defer w.close()
			w.drop = 1000
			w.app(who, 100)
			w.wait(20 * time.Minute)
			last := time.Duration(0)
			for i, e := range w.trace {
				if gap := e.at - last; i > 0 && (gap < 5*time.Second || gap > 5335*time.Millisecond) {
					t.Fatalf("%v between tries", gap)
				}
				last = e.at
			}
			tries[who] = len(w.trace)
		})
	}
	b.wipeAll()
	if tries[0] != tries[1] {
		t.Fatalf("tries: Blood %d, Go %d", tries[0], tries[1])
	}
	// The same with a session: the network dies, one packet goes out, and
	// 15 s to 15.334 s later the handshakes begin.
	var after [2]int
	for who := range 2 {
		synctest.Test(t, func(t *testing.T) {
			w := pair(r, b, newKeys(r), true, false)
			defer w.close()
			w.app(who, 100)
			w.wait(30 * time.Second)
			w.app(1-who, 100)
			w.wait(20 * time.Second)
			w.drop = 1000
			from, seen := time.Since(w.start), len(w.trace)
			w.app(who, 100)
			w.wait(20 * time.Minute)
			if gap := w.trace[seen+1].at - from; gap < 15*time.Second || gap > 15335*time.Millisecond || w.trace[seen+1].size != 148 {
				t.Fatalf("side %d: %v after the last packet: %v", who, gap, w.trace[seen+1])
			}
			after[who] = len(w.trace) - seen
		})
	}
	b.wipeAll()
	if after[0] != after[1] {
		t.Fatalf("after silence: Blood %d, Go %d", after[0], after[1])
	}
	say("a session goes silent: both ask 15 to 15.334 s after their last packet, %d datagrams in all", after[0])
	say("no answer: the Blood and Go both send %d first messages, 5 to 5.334 s apart, and stop", tries[0])
}

// TestTimeline: the same programme of packets over a perfect network, once
// between two devices of wireguard-go and once with the Blood on one or both
// sides, gives the same datagrams at the same times: rekeys, keepalives, all.
//
// On one processor: wireguard-go has a race. When more than one packet has come, expiredSendKeepalive
// sends a keepalive and then sets its timer for another; its sender goroutine, as a rule later, takes the
// timer back. On several processors the second keepalive is now and then sent. The Blood never sends it.
func TestTimeline(t *testing.T) {
	defer runtime.GOMAXPROCS(runtime.GOMAXPROCS(1))
	r, b := setup(t)
	datagrams, programmes := 0, max(4, *rounds/400)
	for i := range programmes {
		type step struct {
			wait time.Duration
			from int
			size int
		}
		var plan []step
		for range 40 {
			// Never on a full second after the start: the Blood's clock counts milliseconds.
			d := time.Duration(r.IntN(pick(r, 20, 3000, 30000, 200000))*2+1) * time.Millisecond
			plan = append(plan, step{d, r.IntN(2), 20 + r.IntN(1261)})
		}
		if i%2 == 0 {
			for j := range plan {
				plan[j].from = 0
			}
		}
		var traces [4][]event
		for kind := range 4 {
			synctest.Test(t, func(t *testing.T) {
				w := pair(r, b, newKeys(r), kind&1 == 1, kind&2 == 2)
				defer w.close()
				for _, s := range plan {
					w.wait(s.wait)
					w.app(s.from, s.size)
				}
				w.wait(700 * time.Second)
				w.ok(t, "programme")
				if len(w.got[0])+len(w.got[1]) != len(plan) {
					t.Fatalf("programme %d, kind %d: %d packets of %d", i, kind, len(w.got[0])+len(w.got[1]), len(plan))
				}
				traces[kind] = w.trace
			})
			for j := range max(len(traces[0]), len(traces[kind])) {
				if j >= len(traces[0]) || j >= len(traces[kind]) || traces[0][j] != traces[kind][j] {
					t.Fatalf("programme %d, Blood on side %d: datagram %d of %d and %d differs:\n%v\n%v", i, kind, j, len(traces[0]), len(traces[kind]),
						traces[0][max(0, j-4):min(len(traces[0]), j+3)], traces[kind][max(0, j-4):min(len(traces[kind]), j+3)])
				}
			}
			datagrams += len(traces[kind])
		}
		b.wipeAll()
	}
	say("timeline: %d programmes of 40 packets, 4 ways each, %d datagrams: same kind, size and time as between two of Go's", programmes, datagrams)
}
