// A relay (DERP over TLS) and a STUN server for a test, on every address of a network that has nothing but itself: relay CERT KEY
package main

import (
	"log"
	"net"
	"net/http"
	"os"

	"tailscale.com/derp/derpserver"
	"tailscale.com/net/stun"
	"tailscale.com/types/key"
	"tailscale.com/types/logger"
)

func main() {
	s := derpserver.New(key.NewNode(), logger.Discard)
	mux := http.NewServeMux()
	mux.Handle("/derp", derpserver.Handler(s))
	mux.HandleFunc("/derp/probe", func(w http.ResponseWriter, r *http.Request) { w.Header().Set("Access-Control-Allow-Origin", "*") })
	mux.HandleFunc("/generate_204", func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(204) })
	u, err := net.ListenUDP("udp4", &net.UDPAddr{Port: 3478})
	if err != nil {
		log.Fatal(err)
	}
	go func() {
		b := make([]byte, 1500)
		for {
			n, from, err := u.ReadFromUDPAddrPort(b)
			if err != nil {
				return
			}
			if tx, err := stun.ParseBindingRequest(b[:n]); err == nil {
				u.WriteToUDPAddrPort(stun.Response(tx, from), from)
			}
		}
	}()
	go http.ListenAndServe(":80", mux)
	log.Fatal(http.ListenAndServeTLS(":443", os.Args[1], os.Args[2], mux))
}
