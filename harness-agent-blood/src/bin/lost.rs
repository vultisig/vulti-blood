//! Found in Vulti: two calls of the core's tools whose steps the app runs one
//! between the other. Both read the vault, then both save the whole entry.
//! Prints what is left of the first one's change. The Blood agent cannot be
//! driven so: between two waits for the user nothing else runs in it.
use vulti_core::agent_tools::{AgentTools, Answer, Call, Choice, Step, Vault};
use vulti_core::vault::Entry;

const NOW: u64 = 1_700_000_000_000;

fn main() {
    let mut e = Entry { id: "shop".into(), host: "shop.example".into(), username: "me".into(), password: "x".into(), updated_at: 1_600_000_000, ..Entry::default() };
    let tools = AgentTools::new("0");
    let read = |e: &Entry| Answer::Vault(Vault::new(1, b"A".to_vec(), vec![e.clone()], vec![]));
    let call = |name: &str, args: &str| tools.frame(format!(r#"{{"id":1,"method":"tools/call","params":{{"name":"{name}","arguments":{args}}}}}"#).as_bytes());
    let mut a = call("vulti_request_access", r#"{"reason":"x"}"#);
    let mut answer = Answer::Done;
    loop {
        answer = match a.next(answer, NOW) {
            Step::Read => read(&e),
            Step::Ask(_) => Answer::Choice(Some(Choice { ids: vec!["shop".into()], minutes: 30 })),
            _ => break,
        };
    }
    let mut label = call("vulti_set_label", r#"{"login_id":"shop","label":"finance"}"#);
    let mut note = call("vulti_note", r#"{"login_id":"shop","add":"a note"}"#);
    let saved = |c: &mut Call, e: &Entry| {
        assert!(matches!(c.next(Answer::Done, NOW), Step::Read));
        match c.next(read(e), NOW) {
            Step::Save(s) => (*s).clone(),
            _ => panic!("a save"),
        }
    };
    let (one, two) = (saved(&mut label, &e), saved(&mut note, &e));
    for s in [one, two] {
        e = s;
    }
    assert!(matches!(label.next(Answer::Done, NOW), Step::Reply(_)) && matches!(note.next(Answer::Done, NOW), Step::Reply(_)));
    println!("label {:?} (set, and answered as set), notes {:?}", e.label, e.notes);
}
