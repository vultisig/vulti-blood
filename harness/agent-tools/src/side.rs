//! One implementation at work: the core here, or a runner's process.

use crate::world::World;
use serde_json::{json, Value};
use std::io::{BufRead, BufReader, Write};
use std::process::{Child, ChildStdin, ChildStdout, Command, Stdio};

enum How {
    Core(Box<World>),
    Process(Child, ChildStdin, BufReader<ChildStdout>),
}

pub struct Side {
    how: How,
    /// What is random on this side, and its name on all.
    names: Vec<(String, String)>,
    given: Vec<String>,
    /// The last frame's reply, as it was.
    pub raw: String,
}

impl Side {
    pub fn core() -> Self {
        Self::of(How::Core(Box::new(World::new(0))))
    }

    pub fn swift(runners: &str) -> Self {
        Self::process(Command::new(format!("{runners}/swift")))
    }

    pub fn kotlin(runners: &str) -> Self {
        let java = std::env::var("JAVA_HOME").unwrap_or("/opt/homebrew/opt/openjdk@17".into());
        let jna = std::env::var("VB_JNA").unwrap_or_else(|_| format!("{}/bindings/kotlin-smoke/lib/jna-5.17.0.jar", std::env::var("VULTI_REPO").unwrap_or_else(|_| concat!(env!("CARGO_MANIFEST_DIR"), "/../../../vulti").into())));
        let mut c = Command::new(format!("{java}/bin/java"));
        c.arg(format!("-Djna.library.path={runners}"));
        // Without a locale (a container) Java 17 reads and writes ASCII.
        c.arg("-Dfile.encoding=UTF-8");
        c.args(["-cp", &format!("{runners}/agent.jar:{runners}/engine.jar:{jna}"), "com.vulti.desktop.core.MainKt"]);
        Self::process(c)
    }

    fn process(mut c: Command) -> Self {
        let mut p = c.stdin(Stdio::piped()).stdout(Stdio::piped()).spawn().expect("the runner starts");
        let (i, o) = (p.stdin.take().unwrap(), BufReader::new(p.stdout.take().unwrap()));
        Self::of(How::Process(p, i, o))
    }

    fn of(how: How) -> Self {
        Self { how, names: Vec::new(), given: Vec::new(), raw: String::new() }
    }

    fn name(&mut self, kind: &str, real: &str) {
        if real.is_empty() || self.given.iter().any(|g| g == real) || self.names.iter().any(|(r, _)| r == real) {
            return;
        }
        let n = self.names.iter().filter(|(_, t)| t.contains(kind)).count() + 1;
        self.names.push((real.into(), format!("«{kind}{n}»")));
    }

    /// `op`, with names for what is random, done here; the answer, named.
    /// `body`: a frame's text.
    pub fn op(&mut self, op: &Value, body: Option<&str>) -> Value {
        if op["op"] == "new" {
            self.names.clear();
            self.given.clear();
        }
        for e in op["entries"].as_array().into_iter().flatten().chain(op.get("entry")) {
            self.given.push(crate::world::text(e, "id").into());
            self.given.push(crate::world::text(e, "password").into());
        }
        // «R*»: the newest rotation.
        let newest = self.names.iter().rfind(|(_, t)| t.starts_with("«R")).map_or("none", |(r, _)| r).to_owned();
        let real = |s: String| self.names.iter().fold(s.replace("«R*»", &newest), |s, (r, t)| if s.contains('«') { s.replace(t, r) } else { s });
        let mut line = real(op.to_string());
        if let Some(b) = body {
            let hex: String = real(b.into()).bytes().map(|b| format!("{b:02x}")).collect();
            line = json!({"op": "frame", "body": hex}).to_string();
        }
        let out: Value = match &mut self.how {
            How::Core(w) => w.op(&serde_json::from_str(&line).unwrap()),
            How::Process(_, i, o) => {
                writeln!(i, "{line}").unwrap();
                i.flush().unwrap();
                let mut back = String::new();
                o.read_line(&mut back).unwrap();
                serde_json::from_str(&back).unwrap_or_else(|e| panic!("{e}: {back:?} for {op}"))
            }
        };
        self.raw = out["a"].as_str().unwrap_or("").to_owned();
        if let Some(reply) = out["a"].as_str().and_then(|a| serde_json::from_str::<Value>(a).ok()) {
            let it = &reply["result"]["structuredContent"];
            for (key, kind) in [("rotation_id", "R"), ("entry_id", "E")] {
                if let Some(id) = it[key].as_str() {
                    self.name(kind, &id.to_owned());
                }
            }
        }
        for e in out["v"].as_array().into_iter().flatten() {
            self.name("E", crate::world::text(e, "id"));
        }
        for p in out["p"].as_array().into_iter().flatten().filter(|p| p["agent"] == true) {
            self.name("P", crate::world::text(p, "password"));
        }
        let named = self.names.iter().fold(out.to_string(), |s, (r, t)| s.replace(r.as_str(), t));
        let mut out: Value = serde_json::from_str(&named).unwrap();
        // The reply is JSON in a text, and what a tool gives is JSON in a text in it.
        if let Some(mut reply) = out["a"].as_str().and_then(|a| serde_json::from_str::<Value>(a).ok()) {
            if let Some(t) = reply["result"]["content"][0]["text"].as_str().and_then(|t| serde_json::from_str::<Value>(t).ok()) {
                assert_eq!(t, reply["result"]["structuredContent"], "the text is the structured answer");
                reply["result"]["content"] = Value::Null;
            }
            out["a"] = reply;
        }
        out
    }
}

impl Drop for Side {
    fn drop(&mut self) {
        if let How::Process(p, ..) = &mut self.how {
            let _ = p.kill();
            let _ = p.wait();
        }
    }
}
