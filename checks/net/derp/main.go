// The harness of blood/net/nacl and blood/net/derp: see README.md.
package main

import (
	"fmt"
	"os"
	"strconv"
)

func check(err error) {
	if err != nil {
		panic(err)
	}
}

var bad int

// wrong records a mismatch: what and where, never bytes that stand for secrets.
func wrong(format string, a ...any) {
	bad++
	if bad <= 10 {
		fmt.Printf("MISMATCH "+format+"\n", a...)
	}
}

func main() {
	arg := func(i, or int) int {
		if len(os.Args) <= i {
			return or
		}
		n, err := strconv.Atoi(os.Args[i])
		check(err)
		return n
	}
	what := ""
	if len(os.Args) > 1 {
		what = os.Args[1]
	}
	switch what {
	case "box":
		boxes(uint64(arg(2, 1)), arg(3, 20000))
	case "stream":
		streams(uint64(arg(2, 1)), arg(3, 20000))
	case "request":
		requests()
	case "live":
		live(os.Args[2])
	case "needles":
		needles(os.Args[2], uint64(arg(3, 1)))
	case "bench":
		bench()
	default:
		fmt.Println("box SEED ROUNDS | stream SEED ROUNDS | request | live DERP-TOOL | bench | needles FILE SEED")
		os.Exit(2)
	}
	if bad > 0 {
		fmt.Printf("%s: %d MISMATCHES\n", what, bad)
		os.Exit(1)
	}
}
