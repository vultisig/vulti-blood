use vb_kit::Rng;
use vb_psl::{names_of, random, rules, Blood};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| v.parse().expect(name))
}

#[test]
fn every_rule() {
    let (blood, rules) = (Blood::load(), rules());
    assert_eq!(rules.iter().filter(|r| !r.starts_with('~')).count(), 10_502);
    let (mut n, mut none, mut wrong) = (0u64, 0u64, 0u64);
    for rule in &rules {
        for name in names_of(rule) {
            let want = psl::domain_str(&name);
            n += 1;
            none += want.is_none() as u64;
            if blood.domain(&name).as_deref() != want {
                wrong += 1;
                if wrong < 9 { println!("  {name}: psl {want:?}, Blood {:?}", blood.domain(&name)); }
            }
        }
    }
    println!("every rule: {n} names, {none} with no domain, {wrong} mismatches");
    assert_eq!(wrong, 0);
}

/// Labels of the list in any order: rules that are nearly there.
#[test]
fn random_names() {
    let (blood, rules) = (Blood::load(), rules());
    let mut labels: Vec<String> = rules.iter().flat_map(|r| r.trim_start_matches(['!', '~']).split('.')).filter(|l| *l != "*").map(String::from).collect();
    labels.sort();
    labels.dedup();
    let (cases, seed) = (env("VB_DIFF_CASES", 1_000_000), env("VB_DIFF_SEED", 1));
    let (mut r, mut wrong) = (Rng::new(seed), 0u64);
    for _ in 0..cases {
        let name = random(&mut r, &labels, &rules);
        wrong += (blood.domain(&name).as_deref() != psl::domain_str(&name)) as u64;
    }
    println!("seed {seed}: {cases} random names, {wrong} mismatches");
    assert_eq!(wrong, 0);
}
