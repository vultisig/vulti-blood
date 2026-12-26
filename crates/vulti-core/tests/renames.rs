//! Saves that wait for a login which has another name by the time they are
//! read (renamed on a device that did not have them yet, or while the vault
//! was locked): what only they hold stays, for the user (SPEC.md 6.7, 6.22).

mod common;

use common::{locked_save, login, save, setup};
use vulti_core::rng::OsRng;
use vulti_core::sync::{Resolution, VaultLog};
use vulti_core::vault::Entry;

/// An agent's new password the site took waits in Review when its login is
/// renamed, with no login to go to.
#[test]
fn an_agents_password_waits_on_when_its_login_is_renamed() {
    let (vault, u) = setup();
    let mut log = VaultLog::default();
    let mine = login("a", "bank.com", "alice", "one", 10);
    save(&vault, &u, &mut log, &mine);
    let rotation = Entry {
        agent_change: true,
        ..login("r", "bank.com", "alice", "the-site-has-it", 20)
    };
    locked_save(&vault, &mut log, &rotation);
    let got = u.reconcile(&vault, &mut log, 21, &mut OsRng).unwrap();
    assert_eq!(got.pending.len(), 1);
    let renamed = Entry {
        username: "alice2".into(),
        updated_at: 30,
        ..mine
    };
    save(&vault, &u, &mut log, &renamed);
    let got = u.reconcile(&vault, &mut log, 31, &mut OsRng).unwrap();
    let there = got.pending.iter().any(|p| p.password == "the-site-has-it")
        || got.entries.iter().any(|e| e.password == "the-site-has-it");
    assert!(there, "the password the site has is gone");
}

/// Two logins on a site, the second saved while locked. The first renamed
/// like the second is not the login that save was meant for: both stay.
#[test]
fn a_login_renamed_like_another_leaves_the_other() {
    let (vault, u) = setup();
    let mut log = VaultLog::default();
    let mine = login("a", "bank.com", "alice", "one", 10);
    save(&vault, &u, &mut log, &mine);
    locked_save(&vault, &mut log, &login("s", "bank.com", "bob", "bobs", 20));
    let got = u.reconcile(&vault, &mut log, 21, &mut OsRng).unwrap();
    let bob = got.entries.iter().find(|e| e.username == "bob").unwrap();
    let bob = bob.id.clone();
    let renamed = Entry {
        username: "bob".into(),
        updated_at: 30,
        ..mine
    };
    save(&vault, &u, &mut log, &renamed);
    let mut got = u.reconcile(&vault, &mut log, 31, &mut OsRng).unwrap();
    for at in 32..35 {
        got = u.reconcile(&vault, &mut log, at, &mut OsRng).unwrap();
    }
    assert!(
        got.entries.iter().any(|e| e.id == bob),
        "deleted; {} logins, waiting: {}",
        got.entries.len(),
        got.pending.len()
    );
}

/// The block on a rename is the app's, on a device that knows of the save. One
/// that has not synced since does not have it.
#[test]
fn an_agents_password_waits_on_after_a_rename_elsewhere() {
    let (vault, u) = setup();
    let (mut mac, mut phone) = (VaultLog::default(), VaultLog::default());
    let mine = login("a", "bank.com", "alice", "one", 10);
    save(&vault, &u, &mut mac, &mine);
    common::sync(&vault, &mut mac, &mut phone);
    let rotation = Entry {
        agent_change: true,
        ..login("r", "bank.com", "alice", "the-site-has-it", 20)
    };
    locked_save(&vault, &mut mac, &rotation);
    let got = u.reconcile(&vault, &mut mac, 21, &mut OsRng).unwrap();
    assert_eq!(got.pending.len(), 1);
    let got = u.reconcile(&vault, &mut phone, 21, &mut OsRng).unwrap();
    assert!(got.pending.is_empty(), "the phone has nothing to go by");
    let renamed = Entry {
        username: "alice2".into(),
        updated_at: 30,
        ..mine
    };
    save(&vault, &u, &mut phone, &renamed);
    common::sync(&vault, &mut mac, &mut phone);
    for log in [&mut mac, &mut phone] {
        let got = u.reconcile(&vault, log, 31, &mut OsRng).unwrap();
        let there = got.pending.iter().any(|p| p.password == "the-site-has-it")
            || got.entries.iter().any(|e| e.password == "the-site-has-it");
        assert!(there, "the password the site has is gone");
    }
}

/// Two setup keys saved on a device that has not heard of a rename: they come
/// after it, find no login, and one login is made of both.
#[test]
fn of_two_codes_that_come_after_a_rename_both_stay() {
    use vulti_core::totp::Totp;
    let (vault, u) = setup();
    let mut log = VaultLog::default();
    let mine = login("a", "bank.com", "alice", "one", 10);
    save(&vault, &u, &mut log, &mine);
    let renamed = Entry {
        username: "alice2".into(),
        updated_at: 30,
        ..mine
    };
    save(&vault, &u, &mut log, &renamed);
    u.reconcile(&vault, &mut log, 31, &mut OsRng).unwrap();
    let keys = ["JBSWY3DPEHPK3PXPJBSWY3DP", "KRSXG5CTMVRXEZLUKRSXG5CT"];
    for (i, key) in keys.iter().enumerate() {
        let edit = Entry {
            edit_of: Some("alice".into()),
            keeps_password: true,
            changes: vec!["totp".into()],
            totp: Some(Totp::from_secret(key, "bank.com", "alice").unwrap()),
            ..login("e", "bank.com", "alice", "one", 40 + i as u64)
        };
        locked_save(&vault, &mut log, &edit);
    }
    let got = u.reconcile(&vault, &mut log, 50, &mut OsRng).unwrap();
    let held = got.entries.iter().filter(|e| e.totp.is_some()).count() + got.pending.len();
    assert_eq!(held, 2, "one of the keys is gone");
}

const KEYS: [&str; 2] = ["JBSWY3DPEHPK3PXPJBSWY3DP", "KRSXG5CTMVRXEZLUKRSXG5CT"];

fn code_edit(key: &str, at: u64) -> Entry {
    Entry {
        edit_of: Some("alice".into()),
        keeps_password: true,
        changes: vec!["totp".into()],
        totp: Some(vulti_core::totp::Totp::from_secret(key, "bank.com", "alice").unwrap()),
        ..login("e", "bank.com", "alice", "one", at)
    }
}

/// Two devices each take the same saves in before they meet: the older key
/// waits once, and either answer settles it on both.
#[test]
fn the_other_code_waits_once_whoever_took_the_saves_in() {
    for keep in [false, true] {
        let (vault, u) = setup();
        let (mut mac, mut phone) = (VaultLog::default(), VaultLog::default());
        locked_save(&vault, &mut mac, &code_edit(KEYS[0], 40));
        // The same key again is no other one.
        locked_save(&vault, &mut mac, &code_edit(KEYS[1], 41));
        locked_save(&vault, &mut mac, &code_edit(KEYS[1], 42));
        common::sync(&vault, &mut mac, &mut phone);
        for (log, now) in [(&mut mac, 50), (&mut phone, 60)] {
            let got = u.reconcile(&vault, log, now, &mut OsRng).unwrap();
            assert_eq!((got.entries.len(), got.pending.len()), (1, 1));
            assert_eq!(got.pending[0].matches, [got.entries[0].id.clone()]);
            assert!(got.pending[0].changes.totp && got.pending[0].keeps_password);
        }
        for at in 61..64 {
            common::sync(&vault, &mut mac, &mut phone);
            for log in [&mut mac, &mut phone] {
                let got = u.reconcile(&vault, log, at, &mut OsRng).unwrap();
                assert_eq!((got.entries.len(), got.pending.len()), (1, 1), "{at}");
                assert_eq!(got.entries[0].totp.as_ref().unwrap().secret, KEYS[1]);
            }
        }
        let got = u.reconcile(&vault, &mut mac, 70, &mut OsRng).unwrap();
        let entry_id = got.entries[0].id.clone();
        let how = if keep {
            Resolution::Update { entry_id }
        } else {
            Resolution::Reject
        };
        u.resolve(
            &vault,
            &mut mac,
            &got.pending[0].record,
            how,
            71,
            &mut OsRng,
        )
        .unwrap();
        common::sync(&vault, &mut mac, &mut phone);
        for log in [&mut mac, &mut phone] {
            let got = u.reconcile(&vault, log, 72, &mut OsRng).unwrap();
            assert!(got.pending.is_empty());
            let e = &got.entries[0];
            assert_eq!(e.totp.as_ref().unwrap().secret, KEYS[usize::from(!keep)]);
            assert_eq!(e.password, "one");
        }
    }
}

/// An agent's password with no login of its own: kept, it is a login; the
/// login deleted, it went with it, on every device; begun after that, it waits.
#[test]
fn an_agents_password_with_no_login_is_the_users_to_settle() {
    let rotation = |at: u64| Entry {
        agent_change: true,
        ..login("r", "bank.com", "alice", "the-site-has-it", at)
    };
    for (at, waits) in [(20, 0), (40, 1)] {
        let (vault, u) = setup();
        let (mut mac, mut phone) = (VaultLog::default(), VaultLog::default());
        let mine = login("a", "bank.com", "alice", "one", 10);
        save(&vault, &u, &mut mac, &mine);
        common::sync(&vault, &mut mac, &mut phone);
        locked_save(&vault, &mut mac, &rotation(at));
        let gone = Entry {
            deleted: true,
            updated_at: 30,
            id: "a".into(),
            ..Entry::default()
        };
        save(&vault, &u, &mut phone, &gone);
        common::sync(&vault, &mut mac, &mut phone);
        for log in [&mut mac, &mut phone] {
            let got = u.reconcile(&vault, log, 50, &mut OsRng).unwrap();
            assert!(got.entries.is_empty());
            assert_eq!(got.pending.len(), waits, "saved at {at}");
        }
        if waits == 0 {
            continue;
        }
        let got = u.reconcile(&vault, &mut mac, 51, &mut OsRng).unwrap();
        assert!(got.pending[0].matches.is_empty() && got.pending[0].agent_change);
        let record = got.pending[0].record.clone();
        u.resolve(
            &vault,
            &mut mac,
            &record,
            Resolution::AddAsNew,
            52,
            &mut OsRng,
        )
        .unwrap();
        common::sync(&vault, &mut mac, &mut phone);
        for log in [&mut mac, &mut phone] {
            let got = u.reconcile(&vault, log, 53, &mut OsRng).unwrap();
            assert!(got.pending.is_empty());
            let e = &got.entries[0];
            assert_eq!((&*e.username, &*e.password), ("alice", "the-site-has-it"));
            assert!(!e.agent_change);
        }
    }
}

/// Each of two devices took in one key for a login neither knew, and only then
/// they meet: the older key waits. A code the user has changed on one of them
/// since is no such, and does not come back.
#[test]
fn of_two_codes_taken_in_apart_both_stay() {
    let (vault, u) = setup();
    let other = |u: &vulti_core::vault::UnlockedVault| {
        let (mut mac, mut phone) = (VaultLog::default(), VaultLog::default());
        for (log, key, at) in [(&mut mac, KEYS[0], 40), (&mut phone, KEYS[1], 41)] {
            locked_save(&vault, log, &code_edit(key, at));
            let got = u.reconcile(&vault, log, 50, &mut OsRng).unwrap();
            assert!(got.entries.len() == 1 && got.pending.is_empty());
        }
        (mac, phone)
    };
    let (mut mac, mut phone) = other(&u);
    for at in 60..63 {
        common::sync(&vault, &mut mac, &mut phone);
        for log in [&mut mac, &mut phone] {
            let got = u.reconcile(&vault, log, at, &mut OsRng).unwrap();
            assert_eq!((got.entries.len(), got.pending.len()), (1, 1), "{at}");
            assert_eq!(got.entries[0].totp.as_ref().unwrap().secret, KEYS[1]);
            assert!(got.pending[0].changes.totp);
        }
    }
    // The user gives the login another code: the one before is theirs to drop.
    let got = u.reconcile(&vault, &mut mac, 64, &mut OsRng).unwrap();
    let record = got.pending[0].record.clone();
    u.resolve(
        &vault,
        &mut mac,
        &record,
        Resolution::Reject,
        65,
        &mut OsRng,
    )
    .unwrap();
    let mut e = got.entries[0].clone();
    e.totp = code_edit("MFRGGZDFMZTWQ2LKMFRGGZDF", 0).totp;
    e.updated_at = 66;
    save(&vault, &u, &mut mac, &e);
    common::sync(&vault, &mut mac, &mut phone);
    for log in [&mut mac, &mut phone] {
        let got = u.reconcile(&vault, log, 67, &mut OsRng).unwrap();
        assert!(got.pending.is_empty(), "{:?}", got.pending);
        assert_eq!(got.entries[0].totp, e.totp);
    }
}
