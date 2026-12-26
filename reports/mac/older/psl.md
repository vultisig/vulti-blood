# The Public Suffix List in Blood

2026-12-26, Linux x86-64, Blood 0.0.22. New: `blood/psl`, `harness-psl`, `seam/psl.h`. An experiment; nothing ships.

**What it is.** `psl.domain_str`, the one function of the `psl` crate that Vulti's `sites.rs` calls. The rules are data, taken from the table compiled into the crate (`src/list.rs` of 2.1.265, the
version Vulti locks, already on this machine: no download). `blood/psl/tools/extract.py` writes them. They were checked against the crate's own `data/rules.txt`: the same rules.
10,502 rules in ASCII; the 459 with other letters are left out, as the crate has each in its `xn--` form and Vulti refuses such a host before it asks.

**The crate is not quite the list, and the port follows the crate.** Where a `*.` rule has longer rules beside it, the crate does not let the star match the first label of those. The rules
have `*.cloud.int.apple` and others below `r.cloud.int.apple`: by the published algorithm `r.cloud.int.apple` is a public suffix; the crate says it is a name under `int.apple`. 25 names are so, marked
`~` in the data. Found by the first run, which had 112 mismatches.

| Run | Result |
|---|---|
| `blood test` | 4 of 4 |
| every rule asked in some 35 ways: 373,213 names; 3,000,000 random names, seeds 1 and 2; clang (`e7e54d8ab5effe30`) | 0 mismatches |
| the same, Blood's own back end (`7e7392a9b0c4723b`) | 0 mismatches |
| broken copies (clang) | 7 of 7 caught. Two of the first seven were no faults and were replaced |

Not checked: names that `sites.rs` never asks (capitals, empty labels, a dot at the end); speed.

**For the owner**
- The rules are Mozilla's, under the Mozilla Public License 2.0; the crate that carries them is under MIT. Vulti ships them already, compiled in. If Blood's copy ever ships it needs the same notice.
- The crate's 25 names are a fault of the crate, by reading the published algorithm. All of them are inside hosting companies' own domains.

Source: crate `psl` 2.1.265 as locked, `src/list.rs`, sha256
`c7b9924f9f0ae84c0800f224608b9b55d142f431eaeb4ef7110347522d7ea718`.
