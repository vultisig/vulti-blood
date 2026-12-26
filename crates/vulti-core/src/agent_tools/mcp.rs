//! The tools as an MCP server (Model Context Protocol, JSON-RPC 2.0). The
//! bundled helper only relays: a line from the agent's MCP client is one
//! frame here, and the reply one line back; an empty reply is none (a
//! notification).

use super::json::{object, Json};
use super::{refuse, Done, MoveSecret, PasswordKind, Run, Stop};
use zeroize::Zeroizing;

const PROTOCOL: &str = "2025-06-18";
const INSTRUCTIONS: &str = include_str!("instructions.txt");
/// What `tools/list` gives: names, what each does, its arguments.
const TOOLS: &str = include_str!("tools.json");

/// `None`: not a JSON object in UTF-8.
pub(super) fn read(body: &[u8]) -> Option<Json> {
    Json::parse(std::str::from_utf8(body).ok()?, "id")
}

pub(super) async fn answer(run: &Run, message: Option<Json>) -> Zeroizing<Vec<u8>> {
    let reply = match &message {
        None => failure(Json::Null, -32700, "parse error"),
        // A notification: nothing is done, and nothing answered.
        Some(m) => match m.get("id") {
            None => return Zeroizing::default(),
            Some(id) => handle(run, m, id.clone()).await,
        },
    };
    let mut text = reply.written();
    Zeroizing::new(std::mem::take(&mut *text).into_bytes())
}

fn failure(id: Json, code: i64, message: &str) -> Json {
    object! {
        "jsonrpc": Json::text("2.0"),
        "id": id,
        "error": object! { "code": Json::Whole(code), "message": Json::text(message) },
    }
}

fn success(id: Json, result: Json) -> Json {
    object! { "jsonrpc": Json::text("2.0"), "id": id, "result": result }
}

async fn handle(run: &Run, m: &Json, id: Json) -> Json {
    let none = object! {};
    let params = m.get("params").filter(|p| p.is_object()).unwrap_or(&none);
    match m.str("method") {
        Some("initialize") => {
            let protocol = params.str("protocolVersion").unwrap_or(PROTOCOL);
            let result = object! {
                "protocolVersion": Json::text(protocol),
                "capabilities": object! { "tools": object! { "listChanged": Json::Bool(true) } },
                "serverInfo": object! {
                    "name": Json::text("vulti"),
                    "version": Json::text(&*run.tools.version),
                },
                "instructions": Json::text(INSTRUCTIONS.trim_end()),
            };
            success(id, result)
        }
        Some("ping") => success(id, none),
        Some("tools/list") => {
            let tools = Json::parse(TOOLS, "").unwrap_or_else(|| object! {});
            success(id, tools)
        }
        Some("tools/call") => {
            let Some(name) = params.str("name") else {
                return failure(id, -32602, "missing tool name");
            };
            let args = params.get("arguments").filter(|a| a.is_object());
            let why = match call(run, name, args.unwrap_or(&none)).await {
                Ok(out) => {
                    let result = object! {
                        "content": content(&out.written()),
                        "structuredContent": out,
                        "isError": Json::Bool(false),
                    };
                    return success(id, result);
                }
                Err(Stop::NoTool) => {
                    return failure(id, -32602, &format!("unknown tool {name}"));
                }
                Err(Stop::Say(why)) => why,
                Err(Stop::Failed) => "Vulti could not do that.".to_owned(),
            };
            let result = object! { "content": content(&why), "isError": Json::Bool(true) };
            success(id, result)
        }
        _ => failure(id, -32601, "method not found"),
    }
}

fn content(text: &str) -> Json {
    Json::List(vec![object! {
        "type": Json::text("text"),
        "text": Json::text(text),
    }])
}

/// An argument that must be there.
fn needed<'a>(args: &'a Json, key: &str) -> Done<&'a str> {
    match args.str(key).filter(|s| !s.is_empty()) {
        Some(s) => Ok(s),
        None => refuse(format!("missing {key}")),
    }
}

/// An argument that is a text or is not there: anything else is refused, not
/// taken as not there.
pub(super) fn text<'a>(args: &'a Json, key: &str) -> Done<Option<&'a str>> {
    match args.get(key) {
        None => Ok(None),
        Some(Json::Text(s)) => Ok(Some(s)),
        Some(_) => refuse(format!("{key} is text.")),
    }
}

/// The same for a number, its fraction cut off.
pub(super) fn number(args: &Json, key: &str) -> Done<Option<i64>> {
    match args.get(key) {
        None => Ok(None),
        Some(Json::Whole(n)) => Ok(Some(*n)),
        Some(Json::Real(r)) => Ok(Some(*r as i64)),
        Some(_) => refuse(format!("{key} is a number.")),
    }
}

/// The same for a yes or no.
fn truth(args: &Json, key: &str) -> Done<Option<bool>> {
    match args.get(key) {
        None => Ok(None),
        Some(Json::Bool(b)) => Ok(Some(*b)),
        Some(_) => refuse(format!("{key} is true or false.")),
    }
}

async fn call(run: &Run, name: &str, args: &Json) -> Done<Json> {
    let login = || needed(args, "login_id");
    let rotation = || needed(args, "rotation_id");
    let index = || Done::Ok(number(args, "password_index")?.unwrap_or(0));
    let yes = |key: &str| Done::Ok(truth(args, key)?.unwrap_or(false));
    match name {
        "vulti_request_access" => run.request_access(needed(args, "reason")?).await,
        "vulti_list_logins" => run.list_logins(args).await,
        "vulti_start_rotation" => {
            let characters = match text(args, "kind")? {
                None | Some("words") => false,
                Some("characters") => true,
                _ => return refuse("kind is words or characters"),
            };
            let id = login()?;
            let length = number(args, "length")?;
            let kind = PasswordKind {
                characters,
                length: length.map(|n| n.clamp(0, 1000) as u32),
                symbols: truth(args, "symbols")?.unwrap_or(true),
            };
            run.start(id, kind, index()?).await
        }
        "vulti_arm_fill" => run.arm(rotation()?, needed(args, "form")?).await,
        "vulti_rotation_status" => run.status(rotation()?).await,
        "vulti_commit_rotation" => run.commit(rotation()?).await,
        "vulti_abort_rotation" => run.abort(rotation()?).await,
        "vulti_check_signin" => {
            let id = login()?;
            run.check_signin(id, index()?, yes("pending")?).await
        }
        "vulti_list_pending" => run.list_pending().await,
        "vulti_settle_pending" => {
            let keep = match needed(args, "action")? {
                "keep" => true,
                "discard" => false,
                _ => return refuse("action is keep or discard."),
            };
            let record = needed(args, "pending_id")?;
            let took_it = yes("site_took_it")?;
            run.settle_pending(record, keep, took_it).await
        }
        "vulti_set_second_factor" => {
            let id = login()?;
            let method = text(args, "second_factor")?.unwrap_or("");
            let detail = text(args, "second_factor_detail")?.unwrap_or("");
            run.set_second_factor(id, method, detail).await
        }
        "vulti_set_label" => {
            let id = login()?;
            let label = text(args, "label")?.unwrap_or("");
            run.set_label(id, label).await
        }
        "vulti_set_site" => run.set_site(login()?, needed(args, "url")?).await,
        "vulti_set_username" => {
            let id = login()?;
            run.set_username(id, needed(args, "username")?).await
        }
        "vulti_note" => {
            let id = login()?;
            let (add, replace) = (text(args, "add")?, text(args, "replace")?);
            run.note(id, add, replace, text(args, "was")?).await
        }
        "vulti_retire" => match text(args, "entry_id")?.filter(|e| !e.is_empty()) {
            Some(entry) => run.retire_made(entry).await,
            None => run.retire(login()?).await,
        },
        "vulti_move_secret" => {
            let id = login()?;
            let asked = MoveSecret {
                kind: needed(args, "type")?,
                from: text(args, "from")?.unwrap_or("notes"),
                part: text(args, "part")?,
                title: text(args, "title")?,
                retire: yes("retire")?,
            };
            run.move_secret(id, &asked).await
        }
        "vulti_convert" => {
            let id = login()?;
            let kind = needed(args, "type")?;
            run.convert(id, kind, text(args, "title")?).await
        }
        "vulti_add_secret" => {
            let kind = needed(args, "type")?;
            let title = needed(args, "title")?;
            run.add_secret(kind, title, needed(args, "text")?).await
        }
        "vulti_end_session" => {
            run.end().await;
            Ok(object! { "ended": Json::Bool(true) })
        }
        _ => Err(Stop::NoTool),
    }
}
