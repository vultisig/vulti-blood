// exporter GO PORT CERT KEY: a TLS 1.3 server of Go's crypto/tls that tells each client, inside the connection, what it exports for
// the cases that src/main.rs and the Blood program have too: one line of hex each. Test keys only.
package main

import (
	"crypto/tls"
	"encoding/hex"
	"fmt"
	"os"
	"strings"
)

func main() {
	cert, err := tls.LoadX509KeyPair(os.Args[2], os.Args[3])
	if err != nil {
		panic(err)
	}
	l, err := tls.Listen("tcp", "127.0.0.1:"+os.Args[1], &tls.Config{Certificates: []tls.Certificate{cert}, MinVersion: tls.VersionTLS13})
	if err != nil {
		panic(err)
	}
	fmt.Println("listening")
	count := make([]byte, 300)
	for i := range count {
		count[i] = byte(i)
	}
	for {
		c, err := l.Accept()
		if err != nil {
			panic(err)
		}
		t := c.(*tls.Conn)
		if err := t.Handshake(); err != nil {
			fmt.Println(err)
			continue
		}
		s := t.ConnectionState()
		out := ""
		for _, x := range []struct {
			label   string
			context []byte
			n       int
		}{{"EXPORTER-test", nil, 32}, {"EXPORTER-test", []byte{}, 32}, {"iroh-relay handshake v1", count[:32], 32}, {"a", count, 1}, {strings.Repeat("x", 249), []byte("ctx"), 500}, {"EXPORTER-long", nil, 8160}} {
			b, err := s.ExportKeyingMaterial(x.label, x.context, x.n)
			if err != nil {
				panic(err)
			}
			out += hex.EncodeToString(b) + "\n"
		}
		fmt.Fprint(t, tls.CipherSuiteName(s.CipherSuite)+"\n"+out)
		t.Close()
	}
}
