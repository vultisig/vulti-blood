// Package wireguard compares blood/net/wireguard with wireguard-go: this
// file is the Blood's side, a program at the end of a pipe (../peer).
package wireguard

import (
	"bufio"
	"encoding/binary"
	"fmt"
	"io"
	"math"
	"os/exec"
)

type blood struct {
	cmd *exec.Cmd
	in  *bufio.Writer
	out *bufio.Reader
	pw  io.Closer
	n   int // requests
}

func startBlood(path string) *blood {
	c := exec.Command(path)
	w, err := c.StdinPipe()
	must(err)
	r, err := c.StdoutPipe()
	must(err)
	must(c.Start())
	return &blood{cmd: c, in: bufio.NewWriterSize(w, 1<<17), out: bufio.NewReaderSize(r, 1<<17), pw: w}
}

func must(err error) {
	if err != nil {
		panic(err)
	}
}

// ask sends one request. A trap in the Blood ends its program, and this panics.
func (b *blood) ask(req []byte) []byte {
	b.n++
	var h [4]byte
	binary.LittleEndian.PutUint32(h[:], uint32(len(req)))
	b.in.Write(h[:])
	b.in.Write(req)
	must(b.in.Flush())
	if _, err := io.ReadFull(b.out, h[:]); err != nil {
		panic(fmt.Sprintf("the Blood program ended at request %d, kind %d: %v, %v", b.n, req[0], err, b.cmd.Wait()))
	}
	r := make([]byte, binary.LittleEndian.Uint32(h[:]))
	_, err := io.ReadFull(b.out, r)
	must(err)
	return r
}

func (b *blood) stop() error {
	b.pw.Close()
	return b.cmd.Wait()
}

func u32(b []byte, v int) []byte    { return binary.LittleEndian.AppendUint32(b, uint32(v)) }
func u64(b []byte, v uint64) []byte { return binary.LittleEndian.AppendUint64(b, v) }
func blob(b, v []byte) []byte       { return append(u32(b, len(v)), v...) }

// tunnel makes one; -1 when the Blood refuses the key.
func (b *blood) tunnel(private, public, psk [32]byte) int {
	q := append([]byte{0}, private[:]...)
	q = append(append(q, public[:]...), psk[:]...)
	return int(int32(binary.LittleEndian.Uint32(b.ask(q))))
}

func (b *blood) wipeAll() { b.ask([]byte{4}) }

const (
	opSend = 1 + iota
	opReceive
	opPoll
)

type reply struct {
	state byte // of send: 1 sealed, 2 queued, 3 refused
	up    bool
	next  uint64 // ms; math.MaxUint64 for none
	out   [][]byte
	inner [][]byte
}

// drive calls the tunnel. With a script its randomness is those bytes.
func (b *blood) drive(slot, op int, ms uint64, wall int64, script, d []byte) reply {
	q := u32([]byte{byte(op)}, slot)
	q = u64(u64(q, ms), uint64(wall))
	if script == nil {
		q = append(q, 0)
	} else {
		q = append(q, 1)
	}
	a := b.ask(blob(blob(q, script), d))
	r := reply{state: a[0], up: a[1] == 1, next: binary.LittleEndian.Uint64(a[2:])}
	a = a[10:]
	for _, l := range []*[][]byte{&r.out, &r.inner} {
		n := binary.LittleEndian.Uint32(a)
		a = a[4:]
		for ; n > 0; n-- {
			k := binary.LittleEndian.Uint32(a)
			*l = append(*l, a[4:4+k:4+k])
			a = a[4+k:]
		}
	}
	if len(a) != 0 {
		panic("bytes left")
	}
	return r
}

const never = math.MaxUint64
