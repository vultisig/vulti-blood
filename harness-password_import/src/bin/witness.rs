//! Prints what each reference says about each difference's input.
use vb_password_import::{gen, Answer, Reference};

fn main() {
    let cases = gen::witnesses();
    let k = Reference::Kotlin.run(&cases);
    let s = Reference::Swift.run(&cases);
    for (i, c) in cases.iter().enumerate() {
        let (a, b) = (Answer::read(&k[i].answer).unwrap(), Answer::read(&s[i].answer).unwrap());
        println!("== {}: {}", c.name, a.aspect(&b));
        println!("  {:?}\n  kotlin {a:?} {:?}\n  swift  {b:?} {:?}", String::from_utf8_lossy(&c.data), k[i].pages, s[i].pages);
    }
}
