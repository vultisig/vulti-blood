//! The local agent's tools (Vulti's SPEC.md 6.22), one implementation in the
//! core (`agent_tools.rs`), against the two there were: AgentRotation.swift
//! with AgentMCP.swift, and AgentRotations.kt with AgentMcpLocal.kt, run
//! unmodified over a vault in memory (`swift/`, `kotlin/`, `build-runners.sh`).
//!
//! A session is a list of ops, one JSON object each: `new`, `unlock` (with the
//! vault's entries the first time), `lock`, `clock`, `frame` (a message of the
//! agent's, in hex), `fill` (a page asks), `filled` (the extension reports),
//! `end`, `choice` and `yes` (what the user answers from now on), and what the
//! user and other devices do: `save`, `typed` (another password), `put` (another site or username), `propose`, `alts`,
//! `resolve`. Each op
//! gives the answer (`a`), the whole vault (`v`), the pending saves (`p`), the
//! access (`g`) and what the user was asked (`asked`).
//!
//! Ids and new passwords are random on every side, so each side's are named by
//! the order they appear in («R1», «E1», «P1»): ops name them so, and answers
//! are compared so.
//!
//! Three pairs, commits in APPS_COMMIT, runners by `build-runners.sh OUT COMMIT KIND`:
//! `base` (the apps before the rule on new sites, with a core at 958e0de and
//! `--features base`), `rule` (the apps' own code with it) and `wrap` (the
//! apps as wrappers of the core, the switch on).
//!
//! `threeway RUNNERS SESSIONS SEED both`, `attacks RUNNERS`, `fuzz COUNT SEED`,
//! `model` (every state of one rotation, STATES at the most). SHOW=1 prints the
//! sessions that differ; made-up vaults only.

pub mod gen;
pub mod rules;
pub mod scripts;
pub mod side;
pub mod world;

/// splitmix64
pub struct Rng(pub u64);

impl Rng {
    pub fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E3779B97F4A7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58476D1CE4E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D049BB133111EB);
        z ^ (z >> 31)
    }

    pub fn below(&mut self, n: usize) -> usize {
        (self.next() % n as u64) as usize
    }

    pub fn one_in(&mut self, n: usize) -> bool {
        self.below(n) == 0
    }

    pub fn of<'a, T: ?Sized>(&mut self, from: &[&'a T]) -> &'a T {
        from[self.below(from.len())]
    }
}
