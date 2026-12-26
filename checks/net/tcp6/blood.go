package main

import (
	"encoding/binary"
	"fmt"
	"os"
	"os/exec"
	"syscall"
)

// bloodHost is the Blood stack in a process of its own, at the end of two
// pipes (blood/net/tcp6/tool.blood, `serve`).
type bloodHost struct {
	cmd    *exec.Cmd
	in, ou int
	now    int64
	buf    []byte
}

var bloodProgram string

func newBlood(addr [16]byte, recv, send uint64) *bloodHost {
	return newBloodWith(addr, recv, send, 64, 4096)
}

func newBloodWith(addr [16]byte, recv, send, backlog, conns uint64) *bloodHost {
	r1, w1, err := os.Pipe()
	check(err)
	r2, w2, err := os.Pipe()
	check(err)
	h := &bloodHost{cmd: exec.Command(bloodProgram, "serve")}
	h.cmd.Stdin, h.cmd.Stdout, h.cmd.Stderr = r1, w2, os.Stderr
	check(h.cmd.Start())
	r1.Close()
	w2.Close()
	h.in, _ = syscall.Dup(int(w1.Fd()))
	h.ou, _ = syscall.Dup(int(r2.Fd()))
	w1.Close()
	r2.Close()
	syscall.SetNonblock(h.in, false)
	syscall.SetNonblock(h.ou, false)
	for _, f := range []int{h.in, h.ou} {
		syscall.Syscall(syscall.SYS_FCNTL, uintptr(f), 1031, 1<<20) // F_SETPIPE_SZ
		syscall.CloseOnExec(f)
	}
	b := append([]byte{}, addr[:]...)
	for _, x := range []uint64{recv, send, backlog, conns} {
		b = binary.BigEndian.AppendUint64(b, x)
	}
	h.send(b)
	return h
}

func (h *bloodHost) send(b []byte) {
	m := binary.BigEndian.AppendUint32(nil, uint32(len(b)))
	m = append(m, b...)
	for len(m) > 0 {
		n, err := syscall.Write(h.in, m)
		if err == syscall.EINTR {
			continue
		}
		if err != nil {
			panic(fmt.Sprint("the Blood is gone: ", err, " ", h.cmd.Wait()))
		}
		m = m[n:]
	}
}

func (h *bloodHost) full(b []byte) {
	for len(b) > 0 {
		n, err := syscall.Read(h.ou, b)
		if err == syscall.EINTR {
			continue
		}
		if n <= 0 || err != nil {
			panic(fmt.Sprint("the Blood is gone: ", err, " ", h.cmd.Wait()))
		}
		b = b[n:]
	}
}

func (h *bloodHost) ask(op []byte) []byte {
	h.send(append(binary.BigEndian.AppendUint64(nil, uint64(h.now/ms)), op...))
	var l [4]byte
	h.full(l[:])
	b := make([]byte, binary.BigEndian.Uint32(l[:]))
	h.full(b)
	return b
}

func (h *bloodHost) Receive(now int64, pkts [][]byte) {
	h.now = now
	var b []byte
	for _, p := range pkts {
		b = append(binary.BigEndian.AppendUint32(append(b, 1), uint32(len(p))), p...)
	}
	h.ask(b)
}

func (h *bloodHost) Poll(now int64) (out [][]byte, next int64) {
	h.now = now
	b := h.ask([]byte{11})
	n := binary.BigEndian.Uint32(b)
	b = b[4:]
	for ; n > 0; n-- {
		l := binary.BigEndian.Uint32(b)
		out = append(out, b[4:4+l])
		b = b[4+l:]
	}
	if t := binary.BigEndian.Uint64(b); t == 1<<64-1 {
		next = never
	} else {
		next = int64(t) * ms
	}
	return
}

func (h *bloodHost) Dial(now int64, to [16]byte, port uint16) Conn {
	h.now = now
	b := h.ask(binary.BigEndian.AppendUint16(append([]byte{2}, to[:]...), port))
	return &bloodConn{h: h, id: [8]byte(b)}
}

func (h *bloodHost) Listen(port uint16) { h.ask(binary.BigEndian.AppendUint16([]byte{3}, port)) }

func (h *bloodHost) Accept(now int64, port uint16) Conn {
	h.now = now
	b := h.ask(binary.BigEndian.AppendUint16([]byte{4}, port))
	if b[0] == 0 {
		return nil
	}
	return &bloodConn{h: h, id: [8]byte(b[1:9]), port: binary.BigEndian.Uint16(b[25:])}
}

func (h *bloodHost) Memory() uint64 { return binary.BigEndian.Uint64(h.ask([]byte{12})) }

func (h *bloodHost) Close() {
	syscall.Close(h.in)
	if err := h.cmd.Wait(); err != nil {
		panic(fmt.Sprint("the Blood ended with ", err))
	}
	syscall.Close(h.ou)
}

type bloodConn struct {
	h    *bloodHost
	id   [8]byte
	port uint16
}

func (c *bloodConn) op(k byte, rest ...byte) []byte {
	return c.h.ask(append(append([]byte{k}, c.id[:]...), rest...))
}

func (c *bloodConn) Write(b []byte) int {
	return int(binary.BigEndian.Uint32(c.op(5, append(binary.BigEndian.AppendUint32(nil, uint32(len(b))), b...)...)))
}

func (c *bloodConn) Read(n int) []byte {
	return c.op(6, binary.BigEndian.AppendUint32(nil, uint32(n))...)[4:]
}

func (c *bloodConn) CloseWrite() { c.op(7) }
func (c *bloodConn) Abort()      { c.op(8) }
func (c *bloodConn) Release()    { c.op(9) }

func (c *bloodConn) State() State {
	s := State(c.op(10)[0])
	return min(s, Other)
}
