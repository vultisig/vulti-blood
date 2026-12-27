// What Go's library makes of HTTPS_PROXY and NO_PROXY: golang.org/x/net/http/httpproxy, asked as derphttp and tshttpproxy do.
// Prints N cases made at random from SEED, a line each: proxy, no_proxy, host, port, and the answer, parted by tabs.
// Built in tailcat's module (README.md).
package main

import (
	"encoding/base64"
	"fmt"
	"math/rand"
	"net"
	"net/url"
	"os"
	"strconv"
	"strings"

	"golang.org/x/net/http/httpproxy"
)

func main() {
	seed, _ := strconv.Atoi(os.Args[1])
	n, _ := strconv.Atoi(os.Args[2])
	r := rand.New(rand.NewSource(int64(seed)))
	pick := func(s ...string) string { return s[r.Intn(len(s))] }
	hosts := []string{"tc301a.ipn.dev", "TC301A.ipn.dev", "ipn.dev", "xipn.dev", "localhost", "127.0.0.1", "127.9.9.9", "10.9.1.1", "10.9.1.255", "192.0.2.7", "::1", "fd00::1", "2001:db8::5", "::ffff:10.9.1.1", "relay", "a.b.example.com"}
	item := func() string {
		switch r.Intn(9) {
		case 0:
			return "*"
		case 1:
			return pick("10.9.1.0/24", "10.0.0.0/8", "0.0.0.0/0", "192.0.2.7/32", "10.9.1.1/33", "2001:db8::/32", "::/0", "fd00::/7", "10.9.1/24", "/8", "10.9.1.0/")
		case 2:
			return pick("10.9.1.1", "192.0.2.7", "fd00::1", "[fd00::1]", "[2001:db8::5]:443", "10.9.1.1:443", "10.9.1.1:80", "::ffff:10.9.1.1", "10.9.1.1:")
		case 3:
			return pick("ipn.dev", ".ipn.dev", "*.ipn.dev", "IPN.dev", "ipn.dev:443", ".ipn.dev:443", "ipn.dev:80", "dev", ".", "*.")
		case 4:
			return pick("example.com", "b.example.com", "relay", "relay:443", ":443", "x*", "tc301a.ipn.dev")
		case 5:
			return pick(" ipn.dev ", "\trelay", "")
		default:
			return pick("other.org", "10.1.1.1", "192.168.0.0/16", "corp")
		}
	}
	for i := 0; i < n; i++ {
		var list []string
		for k := r.Intn(5); k > 0; k-- {
			list = append(list, item())
		}
		no := strings.Join(list, ",")
		proxy := pick("", "http://", "HTTP://", "https://", "socks5://", "x://") + pick("", "", "me:word@", "me@", ":word@", "me:@", "m%40e:p%3Aw@", "a:b:c@", "a@b:c@") +
			pick("proxy.corp", "PROXY.corp", "10.0.0.3", "[fd00::9]", "p", "") + pick("", ":3128", ":80", ":") + pick("", "", "/", "/x?y#z", "?q")
		if r.Intn(30) == 0 {
			proxy = pick("", " ", "http://", "http://a b:1", "http://p:12x", "//p:1", "http://[fd00::9", "http://%zz:1@p:9", "p:q:r")
		}
		host, port := pick(hosts...), pick("443", "443", "8443")
		f := (&httpproxy.Config{HTTPSProxy: proxy, NoProxy: no}).ProxyFunc()
		u, err := f(&url.URL{Scheme: "https", Host: net.JoinHostPort(host, port)})
		ans := "none"
		if err == nil && u != nil {
			def := "80"
			if u.Scheme == "https" {
				def = "443"
			}
			p := u.Port()
			if p == "" {
				p = def
			}
			auth := ""
			if u.User.Username() != "" {
				if pass, ok := u.User.Password(); ok {
					auth = base64.StdEncoding.EncodeToString([]byte(u.User.Username() + ":" + pass))
				}
			}
			ans = fmt.Sprintf("%s %s %v %s", u.Hostname(), p, u.Scheme == "https", auth)
		}
		fmt.Printf("%s\t%s\t%s\t%s\t%s\n", url.QueryEscape(proxy), url.QueryEscape(no), host, port, ans)
	}
}
