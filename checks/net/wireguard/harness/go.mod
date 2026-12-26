module vulti.test/wireguard

go 1.27.4

require (
	github.com/tailscale/wireguard-go v0.0.0-20261117232807-a1800e9c5305
	golang.org/x/crypto v0.59.0
)

require (
	golang.org/x/net v0.62.0 // indirect
	golang.org/x/sys v0.50.0 // indirect
	golang.zx2c4.com/wintun v0.0.0-20230126152724-0fa3db229ce2 // indirect
)

// A copy of the module's own files with hooks/ added (../build-go.sh); go.sum is tailcat's.
replace github.com/tailscale/wireguard-go => ../wireguard-go
