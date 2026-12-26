// A DERP and STUN relay for tailcat on 127.0.0.1 only, with its relay map
// over HTTP, so two test devices on one Mac sync over tailcat with no
// account and no public relay. After checks/net/tailcat-peer/relay.go.
//
//	bench-relay FILE   writes the map's URL to FILE; ends when stdin closes
package main

import (
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/http/httptest"
	"os"

	"tailscale.com/derp/derpserver"
	"tailscale.com/net/stun"
	"tailscale.com/tailcfg"
	"tailscale.com/types/key"
	"tailscale.com/types/logger"
)

func check(err error) {
	if err != nil {
		fmt.Fprintln(os.Stderr, "error:", err)
		os.Exit(1)
	}
}

func main() {
	d := derpserver.New(key.NewNode(), logger.Discard)
	mux := http.NewServeMux()
	mux.Handle("/derp", derpserver.AddWebSocketSupport(d, derpserver.Handler(d)))
	mux.HandleFunc("/derp/probe", derpserver.ProbeHandler)
	mux.HandleFunc("/derp/latency-check", derpserver.ProbeHandler)
	relay := httptest.NewUnstartedServer(mux) // listens on 127.0.0.1
	relay.Config.ErrorLog = log.New(io.Discard, "", 0)
	relay.StartTLS()
	u, err := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1)})
	check(err)
	go func() {
		buf := make([]byte, 2048)
		for {
			n, a, err := u.ReadFromUDPAddrPort(buf)
			if err != nil {
				return
			}
			if tx, err := stun.ParseBindingRequest(buf[:n]); err == nil {
				u.WriteToUDPAddrPort(stun.Response(tx, a), a)
			}
		}
	}()
	m := &tailcfg.DERPMap{Regions: map[tailcfg.DERPRegionID]*tailcfg.DERPRegion{1: {
		RegionID: 1, RegionCode: "local", RegionName: "this Mac", Nodes: []*tailcfg.DERPNode{{
			Name: "local", RegionID: 1, HostName: "127.0.0.1", IPv4: "127.0.0.1", IPv6: "none",
			DERPPort: relay.Listener.Addr().(*net.TCPAddr).Port, STUNPort: u.LocalAddr().(*net.UDPAddr).Port, InsecureForTests: true,
		}}}}}
	maps := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(m)
	}))
	check(os.WriteFile(os.Args[1], []byte(maps.URL+"/derpmap.json"), 0o600))
	io.Copy(io.Discard, os.Stdin)
}
