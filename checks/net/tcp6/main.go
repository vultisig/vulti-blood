// The Blood TCP (blood/net/tcp6) beside gVisor's, set up as tailcat has it.
//
//	vt-tcp6 -blood PROGRAM packets SEED ROUNDS     packets built and read by both
//	vt-tcp6 -blood PROGRAM net SEED [NAME]         transfers over a bad network, virtual time
//	vt-tcp6 -blood PROGRAM many SEED N             N short connections, each way of dialling
//	vt-tcp6 -blood PROGRAM edges                   refusals, breaking off, silence, keepalive
//	vt-tcp6 -blood PROGRAM real                    the same clean transfers in real time
//	vt-tcp6 -blood PROGRAM bench BYTES [MAXPROCS]  goodput
package main

import (
	"flag"
	"fmt"
	"os"
	"strconv"
)

func check(err error) {
	if err != nil {
		panic(err)
	}
}

func num(i int, or uint64) uint64 {
	if flag.NArg() <= i {
		return or
	}
	n, err := strconv.ParseUint(flag.Arg(i), 10, 64)
	check(err)
	return n
}

func main() {
	flag.StringVar(&bloodProgram, "blood", "", "the Blood program")
	flag.Parse()
	ok := false
	switch flag.Arg(0) {
	case "packets":
		ok = packets(num(1, 1), int(num(2, 100000)))
	case "net":
		ok = network(num(1, 1), flag.Arg(2))
	case "many":
		ok = many(num(1, 1), int(num(2, 2000)))
	case "edges":
		ok = edges()
	case "real":
		ok = real()
	case "bench":
		ok = bench(int64(num(1, 1<<30)), int(num(2, 1)))
	default:
		fmt.Fprintln(os.Stderr, "packets | net | many | edges | real | bench")
		os.Exit(2)
	}
	if !ok {
		os.Exit(1)
	}
}
