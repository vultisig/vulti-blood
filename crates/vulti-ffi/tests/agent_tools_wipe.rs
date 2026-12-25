//! The agent's tools hold passwords, and hand them to the app for a page: they
//! stay in no memory that this side gives back. An allocator looks at every
//! block on its way out. (Alone in this file: it is the whole test binary's.)

use std::alloc::{GlobalAlloc, Layout, System};
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering::SeqCst};
use uniffi::{Lift, Lower, LowerReturn, RustBuffer};
use vulti_ffi::*;

/// Of a password; never of anything an agent is told.
const SECRET: &str = "WIPEMEWIPEME";
const NOW: u64 = 1_700_000_000_000;

static ON: AtomicBool = AtomicBool::new(false);
static LEFT: AtomicUsize = AtomicUsize::new(0);

struct Looking;

// `realloc` is the default one: alloc, copy, dealloc.
unsafe impl GlobalAlloc for Looking {
    unsafe fn alloc(&self, l: Layout) -> *mut u8 {
        System.alloc_zeroed(l)
    }
    unsafe fn dealloc(&self, p: *mut u8, l: Layout) {
        if ON.load(SeqCst) {
            let block = std::slice::from_raw_parts(p, l.size());
            if block
                .windows(SECRET.len())
                .any(|w| w.eq_ignore_ascii_case(SECRET.as_bytes()))
            {
                LEFT.fetch_add(1, SeqCst);
            }
        }
        System.dealloc(p, l)
    }
}

#[global_allocator]
static LOOKING: Looking = Looking;

struct App {
    tools: std::sync::Arc<AgentTools>,
    login: Entry,
    pending: Vec<PendingSave>,
}

impl App {
    fn answer(&mut self, step: AgentStep) -> Option<AgentAnswer> {
        let vault = |a: &App| AgentAnswer::Vault {
            session: 1,
            vault: vec![1],
            entries: vec![a.login.clone()],
            pending: a.pending.clone(),
        };
        Some(match step {
            AgentStep::Read => vault(self),
            AgentStep::Ask { suggested, .. } => AgentAnswer::Choice {
                ids: suggested,
                minutes: 60,
            },
            AgentStep::NewPassword { .. } => AgentAnswer::Password {
                password: format!("{SECRET}-new"),
            },
            AgentStep::Propose { entry } => {
                self.pending = vec![PendingSave {
                    record: "r".into(),
                    host: entry.host,
                    username: entry.username,
                    password: entry.password,
                    notes: String::new(),
                    edit_of: None,
                    second_factor: None,
                    keeps_password: false,
                    saved_at: 1,
                    matches: vec![self.login.id.clone()],
                    retire: false,
                    changes: vec!["password".into()],
                    note_line: String::new(),
                    item: None,
                    agent_change: true,
                }];
                vault(self)
            }
            AgentStep::Save { entry } => {
                self.login = entry;
                AgentAnswer::Done
            }
            AgentStep::Resolve { .. } => {
                self.pending.clear();
                AgentAnswer::Done
            }
            _ => return None,
        })
    }

    /// A call as the binding makes it, looked at only while this side runs.
    /// (The buffers are the app's to free.)
    fn run(&mut self, call: std::sync::Arc<AgentCall>) -> AgentStep {
        let mut answer = AgentAnswer::Done;
        loop {
            let sent: RustBuffer = <AgentAnswer as Lower<UniFfiTag>>::lower(answer);
            ON.store(true, SeqCst);
            let taken = <Wiped<AgentAnswer> as Lift<UniFfiTag>>::try_lift(sent).unwrap();
            let out =
                <Wiped<AgentStep> as LowerReturn<UniFfiTag>>::lower_return(call.next(taken, NOW));
            ON.store(false, SeqCst);
            let out = out.unwrap_or_else(|_| panic!("no error is lowered"));
            let step = <AgentStep as Lift<UniFfiTag>>::try_lift(out).unwrap();
            let end = matches!(
                step,
                AgentStep::Reply { .. }
                    | AgentStep::Fill { .. }
                    | AgentStep::NoFill
                    | AgentStep::Done
            );
            if end {
                return step;
            }
            answer = self.answer(step).expect("a step this test answers");
        }
    }

    fn tool(&mut self, name: &str, args: &str) -> String {
        let frame = format!(
            r#"{{"id":1,"method":"tools/call","params":{{"name":"{name}","arguments":{args}}}}}"#
        );
        let call = self.tools.frame(Wiped(frame.into_bytes()));
        let AgentStep::Reply { frame } = self.run(call) else {
            panic!("a frame ends in a reply");
        };
        let reply = String::from_utf8(frame).unwrap();
        assert!(!reply.contains(SECRET), "{name} said a password");
        assert!(reply.contains(r#""isError":false"#), "{name} refused");
        reply
    }

    fn page(&mut self, change: bool) -> bool {
        let call = self.tools.fill("shop.example".into());
        matches!(self.run(call), AgentStep::Fill { current, change: c, .. } if c == change && current.starts_with(SECRET))
    }
}

#[test]
fn no_password_is_left_on_this_side() {
    // UniFFI's own way is seen to leave a copy.
    let password = SECRET.to_owned();
    let sent = <AgentAnswer as Lower<UniFfiTag>>::lower(AgentAnswer::Password { password });
    ON.store(true, SeqCst);
    drop(<AgentAnswer as Lift<UniFfiTag>>::try_lift(sent));
    ON.store(false, SeqCst);
    assert_ne!(LEFT.swap(0, SeqCst), 0);

    let mut login = new_login(
        "shop.example".into(),
        "me".into(),
        format!("{SECRET}-old"),
        String::new(),
        true,
        None,
        String::new(),
        1,
    )
    .0;
    login.password_history = vec![PastPassword {
        password: format!("{SECRET}-older"),
        replaced_at: 1,
    }];
    let id = login.id.clone();
    let mut app = App {
        tools: AgentTools::new("1".into()),
        login,
        pending: Vec::new(),
    };
    let on_login = format!(r#"{{"login_id":"{id}"}}"#);
    let start = |app: &mut App| {
        let reply = app.tool("vulti_start_rotation", &on_login);
        let at = reply.find("rotation_id").expect("a rotation") + 14;
        let rest = reply[at..].trim_start_matches(|c: char| !c.is_ascii_hexdigit());
        rest[..16].to_owned()
    };
    let arm = |r: &str, form: &str| format!(r#"{{"rotation_id":"{r}","form":"{form}"}}"#);
    let of = |r: &str| format!(r#"{{"rotation_id":"{r}"}}"#);
    let report = |new: u32| AgentToolReport {
        username: true,
        current: true,
        new,
        code: false,
        reason: None,
        after: None,
    };

    app.tool("vulti_request_access", r#"{"reason":"x"}"#);
    app.tool("vulti_list_logins", "{}");
    app.tool(
        "vulti_note",
        &format!(r#"{{"login_id":"{id}","add":"a line"}}"#),
    );
    // Committed.
    let r = start(&mut app);
    app.tool("vulti_arm_fill", &arm(&r, "change"));
    assert!(app.page(true));
    app.tools.filled(r.clone(), report(2), NOW);
    app.tool("vulti_list_pending", "{}");
    app.tool("vulti_commit_rotation", &of(&r));
    // Aborted, checked, moved into a secret, left open at a lock and at the end.
    let r = start(&mut app);
    app.tool("vulti_abort_rotation", &of(&r));
    app.tool("vulti_check_signin", &on_login);
    assert!(app.page(false));
    start(&mut app);
    ON.store(true, SeqCst);
    app.tools.locked();
    ON.store(false, SeqCst);
    start(&mut app);
    let end = app.tools.end();
    app.run(end);
    app.tool("vulti_request_access", r#"{"reason":"x"}"#);
    let kind = r#""type":"Private key","title":"x""#;
    app.tool("vulti_convert", &format!(r#"{{"login_id":"{id}",{kind}}}"#));
    ON.store(true, SeqCst);
    drop(app.tools);
    ON.store(false, SeqCst);
    assert_eq!(LEFT.load(SeqCst), 0);
}
