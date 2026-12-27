# A release build that prints nothing at a trap or a crash

A program's trap prints run-time values (`index 200 out of bounds for len 4`, where 200 came from a secret), and its
signal report prints the fault address (which can be secret bytes used as a pointer). A caught library trap hands the
same values to the host. Nothing switches this off for traps: `BLOOD_BACKTRACE=0` is an environment variable and covers
the backtrace only (read in the source).

For programs that hold secrets, stderr and logs must get neither.

Wish: a build switch under which traps and crashes print nothing and `blood_last_trap_msg` carries the kind and the site
only. Today one has to point stderr at `/dev/null` and replace the signal handlers after the runtime.
