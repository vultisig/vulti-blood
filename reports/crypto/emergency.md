# emergency.rs in Blood (experiment, 2026-12-25)

## State

IN PROGRESS. All of vulti-core's `emergency.rs` (3f6bfc16) but its calls into
`picture.rs` is written in `blood/emergency`; its Blood tests pass, the five
pins of the core's `hash_pins.rs` `emergency_keys` are reproduced, and a small
differential run (2 % of the counts) gave 0 mismatches. Being done: full runs,
broken copies, constant time, stack residue, speed.
