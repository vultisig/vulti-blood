// Run the original Go filter and emit packed decisions for the Blood test.
package main

import (
	"fmt"
	"oracle/replay"
)

func main() {
	const limit = uint64(1<<64 - 1<<13 - 1)
	var filter replay.Filter
	fmt.Print("priv const EXPECTED: str = \"")
	for round := uint64(0); round < 65536; round++ {
		i := round % 16384
		if i == 0 {
			filter.Reset()
		}
		top := uint64(9000)
		switch round / 16384 {
		case 1:
			top = limit - 16384
		case 2:
			top = 0
		case 3:
			top = limit - 8192
			i %= 8192
		}
		c := top + i
		var mask byte
		for j, n := range []uint64{c, c, c + 8191, c + 63, c + 64, c + 62, c + 8192, c + 64} {
			if filter.ValidateCounter(n, limit) {
				mask |= 1 << j
			}
		}
		fmt.Printf("%02x", mask)
	}
	fmt.Println("\"")
}
