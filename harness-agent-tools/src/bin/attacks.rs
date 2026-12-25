//! attacks RUNNERS|- [swift|kotlin|both] : the scripted attacks, on the core and the apps' own code: which work.
//! With "-", the core alone. Exits 1 when one works.

use serde_json::{json, Value};
use vb_agent_tools::{rules::Rules, scripts, side::Side};

fn main() {
    let runners = std::env::args().nth(1).expect("RUNNERS or -");
    let mut sides = vec![("core", Side::core())];
    let which = std::env::args().nth(2).unwrap_or("both".into());
    if runners != "-" {
        if which != "kotlin" {
            sides.push(("swift", Side::swift(&runners)));
        }
        if which != "swift" {
            sides.push(("kotlin", Side::kotlin(&runners)));
        }
    }
    let mut worked = 0;
    for s in scripts::all() {
        let mut said = Vec::new();
        for (side, how) in &mut sides {
            let mut rules = Rules::default();
            let mut broken = Vec::new();
            let mut outs: Vec<Value> = Vec::new();
            for step in &s.steps {
                let (op, body, tool) = match step {
                    scripts::Do::Op(o) => (o.clone(), None, ""),
                    scripts::Do::Tool(name, args) => {
                        let m = json!({"id": 1, "method": "tools/call", "params": {"name": name, "arguments": args}});
                        (json!({"op": "frame"}), Some(m.to_string()), *name)
                    }
                };
                let out = how.op(&op, body.as_deref());
                broken.extend(rules.see(&op, tool, &how.raw, &out).err());
                outs.push(out);
            }
            let works = (s.works)(&outs);
            worked += works as u32;
            said.push(format!("{side}: {}{}", if works { "WORKS" } else { "no" }, if broken.is_empty() { "" } else { " (a rule broken)" }));
            if !works && !broken.is_empty() {
                println!("  {side} {broken:?}");
                worked += 1;
            }
        }
        println!("{:80} {}", s.name, said.join("   "));
    }
    println!("{} attacks, {worked} worked", scripts::all().len());
    std::process::exit((worked > 0) as i32);
}
