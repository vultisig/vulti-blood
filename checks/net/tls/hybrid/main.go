// Go's crypto/tls as the server of handshakes that ../../tailcat's program makes (`shake`), with each choice of groups; what was agreed on, and
// whether Go's own client would have got the same.
//
//	hybrid TOOL SCRATCH
package main

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/binary"
	"encoding/pem"
	"fmt"
	"io"
	"math/big"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"time"
)

func check(err error) {
	if err != nil {
		panic(err)
	}
}

// tap keeps what the client says first.
type tap struct {
	net.Conn
	first []byte
	flip  int // of the server's bytes, the one to spoil; 0 for none
	sent  int
}

func (t *tap) Read(b []byte) (int, error) {
	n, err := t.Conn.Read(b)
	if len(t.first) < 1<<15 {
		t.first = append(t.first, b[:n]...)
	}
	return n, err
}

func (t *tap) Write(b []byte) (int, error) {
	if t.flip >= t.sent && t.flip < t.sent+len(b) && t.flip > 0 {
		b = append([]byte{}, b...)
		b[t.flip-t.sent] ^= 1
	}
	t.sent += len(b)
	return t.Conn.Write(b)
}

// shares tells the groups and share lengths of a ClientHello in one record.
func shares(rec []byte) (groups []uint16, out [][2]int) {
	b := rec[5+4+2+32:]
	b = b[1+int(b[0]):]
	b = b[2+int(binary.BigEndian.Uint16(b)):]
	b = b[1+int(b[0]):]
	b = b[2 : 2+int(binary.BigEndian.Uint16(b))]
	for len(b) >= 4 {
		ty, n := binary.BigEndian.Uint16(b), int(binary.BigEndian.Uint16(b[2:]))
		body := b[4 : 4+n]
		switch ty {
		case 10:
			for x := body[2:]; len(x) > 0; x = x[2:] {
				groups = append(groups, binary.BigEndian.Uint16(x))
			}
		case 51:
			for x := body[2:]; len(x) > 0; {
				l := int(binary.BigEndian.Uint16(x[2:]))
				out = append(out, [2]int{int(binary.BigEndian.Uint16(x)), l})
				x = x[4+l:]
			}
		}
		b = b[4+n:]
	}
	return
}

func main() {
	tool, dir := os.Args[1], os.Args[2]
	check(os.MkdirAll(dir, 0700))
	k, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	check(err)
	c := &x509.Certificate{SerialNumber: big.NewInt(1), Subject: pkix.Name{CommonName: "root"}, NotBefore: time.Now().Add(-time.Hour), NotAfter: time.Now().Add(time.Hour),
		IsCA: true, BasicConstraintsValid: true, KeyUsage: x509.KeyUsageDigitalSignature | x509.KeyUsageCertSign}
	der, err := x509.CreateCertificate(rand.Reader, c, c, &k.PublicKey, k)
	check(err)
	lk, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	check(err)
	lc := &x509.Certificate{SerialNumber: big.NewInt(2), Subject: pkix.Name{CommonName: "relay"}, NotBefore: c.NotBefore, NotAfter: c.NotAfter,
		IPAddresses: []net.IP{net.ParseIP("127.0.0.1")}, KeyUsage: x509.KeyUsageDigitalSignature, ExtKeyUsage: []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth}}
	leaf, err := x509.CreateCertificate(rand.Reader, lc, c, &lk.PublicKey, k)
	check(err)
	root := filepath.Join(dir, "root.pem")
	check(os.WriteFile(root, pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: der}), 0600))
	bad := 0
	for _, x := range []struct {
		name   string
		curves []tls.CurveID
		want   tls.CurveID // 0: no handshake
		retry  bool
		flip   int
		count  int
	}{
		{"Go's defaults", nil, tls.X25519MLKEM768, false, 0, 300},
		{"the hybrid alone", []tls.CurveID{tls.X25519MLKEM768}, tls.X25519MLKEM768, false, 0, 20},
		{"X25519 alone", []tls.CurveID{tls.X25519}, tls.X25519, false, 0, 20},
		{"P-256 alone, so a second hello", []tls.CurveID{tls.CurveP256}, tls.CurveP256, true, 0, 20},
		{"P-384 alone", []tls.CurveID{tls.CurveP384}, 0, false, 0, 2},
		// ServerHello: record 5, message 4, version 2, random 32, id 33, suite 2, compression 1, length 2, supported_versions 6 or key_share first.
		{"a bit of the ciphertext turned", nil, 0, false, 500, 5},
		{"a bit of the server's X25519 key turned", nil, 0, false, 5 + 4 + 2 + 32 + 33 + 2 + 1 + 2 + 6 + 8 + 1088 + 5, 5},
	} {
		l, err := net.Listen("tcp4", "127.0.0.1:0")
		check(err)
		conf := &tls.Config{Certificates: []tls.Certificate{{Certificate: [][]byte{leaf}, PrivateKey: lk}}, CurvePreferences: x.curves, MinVersion: tls.VersionTLS13}
		got := map[string]int{}
		var hello []byte
		done := make(chan struct{})
		go func() {
			defer close(done)
			for {
				c, err := l.Accept()
				if err != nil {
					return
				}
				t := &tap{Conn: c, flip: x.flip}
				s := tls.Server(t, conf)
				c.SetDeadline(time.Now().Add(5 * time.Second))
				if err := s.Handshake(); err != nil {
					got["no handshake"]++
				} else {
					st := s.ConnectionState()
					got[fmt.Sprintf("%v retry=%v", st.CurveID, st.HelloRetryRequest)]++
					io.Copy(io.Discard, s)
				}
				hello = t.first
				c.Close()
			}
		}()
		began := time.Now()
		out, _ := exec.Command(tool, "shake", strconv.Itoa(l.Addr().(*net.TCPAddr).Port), strconv.Itoa(x.count), root).CombinedOutput()
		took := time.Since(began)
		l.Close()
		<-done
		want := "no handshake"
		if x.want != 0 {
			want = fmt.Sprintf("%v retry=%v", x.want, x.retry)
		}
		good := len(got) == 1 && got[want] > 0 && (x.want == 0 || got[want] == x.count)
		g, sh := shares(hello)
		if fmt.Sprint(sh) != "[[4588 1216] [29 32]]" || fmt.Sprint(g) != "[4588 29 23]" {
			good = false
		}
		m := "ok    "
		if !good {
			m = "FAILED"
			bad++
		}
		fmt.Printf("%s %-42s %v, offered %v with shares %v; %.2f ms each; %.60q\n", m, x.name, got, g, sh, float64(took.Microseconds())/1000/float64(x.count), out)
	}
	if bad > 0 {
		os.Exit(1)
	}
}
