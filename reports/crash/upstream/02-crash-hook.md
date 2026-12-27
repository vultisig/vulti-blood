# A hook for crashes and traps that receives addresses only

Today a program's trap prints (with run-time values: `index 9 out of bounds for len 4`) and exits, and its signal
report prints the fault address; neither can be replaced or filtered for a trap. A library has no signal report, and a
caught trap leaves a message but no address.

For a program that holds secrets, stderr and logs must not get values or data addresses.

Wish: (a) a build switch or a registered `signal_safe` callback that gets {kind, site, code addresses as module offsets}
and replaces the printed text, for traps and signals; (b) in a library, the trap's code address beside
`blood_last_trap_msg`; (c) a way to leave run-time values out of the message.
