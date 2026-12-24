//! `importtime COMMIT`: an import of 1,000 and of 100,000 rows into a vault of
//! 1,000 logins, from the file's bytes to the entries to save: the apps as
//! they are at APPS_COMMIT, and at COMMIT with the core's importer. Medians of
//! 9 runs in one process, warmed up; and the most memory a process that does
//! it once takes (`/usr/bin/time -l`), beside one that imports one row.

use std::process::Command;
use vb_import_rust::{App, Apps};
use vb_kit::Frame;
use vb_password_import::{Case, Login};

fn case(rows: usize) -> Case {
    let mut csv = String::from("Title,URL,Username,Password,Notes,OTPAuth\r\n");
    for i in 0..rows {
        csv += &format!("Site {i},https://www.site{i}.example/login,user{i}@example.com,\"pw,{i}\",{},\r\n", if i % 5 == 0 { "a note" } else { "" });
    }
    let have = |i: usize| Login {
        host: format!("site{}.example", i * 7),
        username: format!("user{}@example.com", i * 7),
        password: format!("pw,{}", i * 7),
        ..Login::default()
    };
    Case { name: String::new(), data: csv.into_bytes(), existing: (0..1000).map(have).collect(), later: vec![] }
}

fn main() {
    let commit = std::env::args().nth(1).expect("importtime COMMIT");
    let old = Apps::of("apps", include_str!("../../APPS_COMMIT").trim());
    let new = Apps::of("new", &commit);
    let dir = std::env::temp_dir();
    let file = |rows: usize| {
        let path = dir.join(format!("vb-import-{}-{rows}", std::process::id()));
        let mut f = Frame::new();
        f.count(1);
        f.raw(&case(rows).frame());
        std::fs::write(&path, f.as_slice()).unwrap();
        path
    };
    println!("| app | rows | code | median ms | fastest ms | peak MB (one row: MB) |\n|---|---|---|---|---|---|");
    let one = file(1);
    for rows in [1_000, 100_000] {
        let path = file(rows);
        for app in [App::Kotlin, App::Swift] {
            for (name, apps, on) in [("before, as released", &old, false), ("before, the core's sites", &old, true), ("the core's", &new, true)] {
                let warm = if rows == 1_000 && app == App::Kotlin { "300" } else { "3" };
                let out = apps.command(app, on).arg("bench").arg(&path).args([warm, "9"]).output().unwrap();
                assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
                let out = String::from_utf8(out.stdout).unwrap();
                let ns: Vec<f64> = out.split(' ').take(2).map(|n| n.parse::<f64>().unwrap() / 1e6).collect();
                let peak = |p| {
                    let c = apps.command(app, on);
                    let out = Command::new("/usr/bin/time").arg("-l").arg(c.get_program()).args(c.get_args()).arg("bench").arg(p).args(["0", "1"]).output().unwrap();
                    let text = String::from_utf8(out.stderr).unwrap();
                    let line = text.lines().find(|l| l.contains("maximum resident")).expect("time -l");
                    line.split_whitespace().next().unwrap().parse::<f64>().unwrap() / 1e6
                };
                println!("| {app:?} | {rows} | {name} | {:.1} | {:.1} | {:.0} ({:.0}) |", ns[0], ns[1], peak(&path), peak(&one));
            }
        }
        let _ = std::fs::remove_file(path);
    }
    let _ = std::fs::remove_file(one);
}
