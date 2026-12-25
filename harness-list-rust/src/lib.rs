//! The list rule in Vulti's core (`vulti_core::list_model`, branch
//! align-core) against the apps' own Kotlin and Swift as they were before it
//! (APPS_COMMIT, unmodified; build-refs.sh builds them into programs), on
//! harness-list_model's cases and on nastier ones (`nasty`).

pub mod nasty;

use new_core::list_model::{self as list, Ask as CoreAsk, Factor as Way, Index, Rows, Sort, KINDS};
use new_core::{blob, item, totp, vault};
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::Arc;
use vb_list_model::model::*;

/// Points harness-list_model's runners at this harness's.
pub fn refs() {
    let dir = std::env::var_os("VB_LR_REFS").map_or_else(
        || vb_kit::repo_root().join("target/m-listmodel").join(format!("refs-{}", &include_str!("../APPS_COMMIT")[..8])),
        PathBuf::from,
    );
    assert!(dir.join("runner-swift").exists(), "run harness-list-rust/build-refs.sh first");
    std::env::set_var("VB_LM_REFS", dir);
}

pub fn core_entry(e: &Entry) -> vault::Entry {
    let mut c = vault::Entry {
        id: e.id.clone(),
        host: e.host.clone(),
        username: e.username.clone(),
        password: e.password.clone(),
        notes: e.notes.clone(),
        label: e.label.clone(),
        created_at: e.created,
        updated_at: e.updated,
        retired_at: e.retired,
        deleted: e.deleted,
        ..Default::default()
    };
    if e.totp {
        c.totp = Some(totp::parse_otpauth("otpauth://totp/Shop:bob?secret=JBSWY3DPEHPK3PXP&issuer=Shop").unwrap());
    }
    c.second_factor = e.second.as_ref().map(|(m, d)| vault::SecondFactor { method: m.clone(), detail: d.clone() });
    c.file = e.file.as_ref().map(|f| blob::FileRef { label: f.label.clone(), name: f.name.clone(), folder: f.folder.clone(), ..Default::default() });
    c.item = e.item.as_ref().map(|i| {
        let mut it = item::Item::default();
        it.kind = i.kind.clone();
        it.title = i.title.clone();
        it.fields = i.fields.clone();
        it.folder = i.folder.clone();
        it
    });
    c
}

pub fn index(v: &[Entry]) -> Index {
    let v: Vec<vault::Entry> = v.iter().map(core_entry).collect();
    Index::new(Arc::new(Rows::of(&v)), &HashMap::new())
}

pub const SORTS: [Sort; 6] = [Sort::Name, Sort::Newest, Sort::Changed, Sort::Label, Sort::Username, Sort::Retired];

/// The core's answer, in the words of the apps' runners.
pub fn answer(ix: &Index, ask: &Ask) -> Answer {
    match ask {
        Ask::View { query, sort, filter, factor, only, used } => {
            let only = only.as_ref().map(|o| ix.pick(o));
            let factor = match factor.0 {
                0 => None,
                1 => Some(Way::Vulti),
                2 => Some(Way::Email(factor.1.clone())),
                3 => Some(Way::Number(factor.1.clone())),
                4 => Some(Way::Other),
                _ => Some(Way::None),
            };
            let v = ix.view(&CoreAsk { query, sort: SORTS[*sort as usize], kind: KINDS[*filter as usize], factor, pill: None, used }, only.as_ref());
            let mut at = 0;
            let groups = v
                .groups
                .iter()
                .map(|g| {
                    let from = at;
                    at += g.count as usize;
                    (g.key.clone(), g.name.clone(), v.rows[from..at].to_vec())
                })
                .collect();
            assert!(v.groups.is_empty() || at == v.rows.len());
            let mut line = 0;
            let sections: Vec<(u8, Vec<Row>)> = v
                .sections
                .iter()
                .map(|(l, n)| {
                    let rows = (line..line + n)
                        .map(|i| match v.sites.iter().find(|s| s.line == i) {
                            Some(s) => Row::Site(s.shown.clone(), s.logins.clone()),
                            None => Row::One(v.lines[i as usize]),
                        })
                        .collect();
                    line += n;
                    (*l, rows)
                })
                .collect();
            assert_eq!(line as usize, v.lines.len());
            Answer::View(View {
                grouped: match *sort {
                    LABEL => 1,
                    USERNAME => 2,
                    _ => 0,
                },
                groups,
                flat: v.recent.iter().chain(v.rows.iter().filter(|r| !v.recent.contains(r))).copied().collect(),
                recent: v.recent,
                long: v.long as u8,
                rows: v.lines.len() as u32,
                sections,
                sorts: (0..=RETIRED).filter(|s| *s != RETIRED || *sort == RETIRED || v.retired).collect(),
                filters: (0..=ALL).filter(|f| !(CARDS..ALL).contains(f) || f == filter || v.held[*f as usize]).collect(),
                filtered: v.filter as u8,
                factors: Some(
                    ix.factors(None)
                        .into_iter()
                        .map(|(f, shown, _)| match f {
                            Way::Vulti => (1, String::new(), shown),
                            Way::Email(a) => (2, a, shown),
                            Way::Number(d) => (3, d, shown),
                            Way::Other => (4, String::new(), shown),
                            Way::None => (5, String::new(), shown),
                        })
                        .collect(),
                ),
                visible: v.rows,
            })
        }
        Ask::Site { host, used } => Answer::Site(ix.site(host, used)),
        Ask::Files { folder, query, extra, from, to, parent, name, same } => {
            let shown = ix.folders(extra);
            let mut folders = shown.clone();
            folders.sort();
            let mut targets = vec![String::new()];
            targets.extend(list::folders_in_order(folders.clone()));
            assert_eq!(targets[1..], shown);
            Answer::Files(Files {
                subfolders: list::folders_inside(folder, folders.clone()),
                inside: ix.files_in(folder),
                count: ix.count_in(folder),
                search: ix.files_found(query),
                targets,
                moved: ix.moved(from, to),
                named: list::folder_named(parent, name, &folders, same.as_deref()),
                folders,
            })
        }
        // The Recent record stays in the apps: nothing to compare.
        Ask::Used { .. } => Answer::Used { noted: vec![], merged: None, by_recent: vec![] },
        Ask::Text { title, file, size, point } => {
            let t = list::file_type(file);
            Answer::Text {
                letter: list::letter(title),
                kind: if t.is_empty() { "FILE".into() } else { t },
                size: list::file_size(*size, point),
                key: new_core::sites::fold(title),
                trimmed: new_core::sites::trim(title).to_owned(),
            }
        }
    }
}
