| Row | f23, own | f25, own | f23, clang | f25, clang | |
|---|---|---|---|---|---|
| totpCode | 0.76 | 0.83 | 0.80 | 0.79 | slower, own |
| parseOtpauth | 0.93 | 0.93 | 0.89 | 0.90 |  |
| generatePassword | 0.35 | 0.35 | 0.35 | 0.34 |  |
| passwordHealth, 1,000 logins | 0.46 | 0.47 | 0.45 | 0.46 |  |
| loginsCsv, 1,000 logins | 0.94 | 0.94 | 0.93 | 0.93 |  |
| siteLabels | 1.04 | 1.10 | 1.02 | 1.04 | slower, own; over 1.00, own; over 1.00, clang |
| sealFile, 1 MB | 0.65 | 0.67 | 0.67 | 0.65 |  |
| openFile, 1 MB | 0.69 | 0.70 | 0.69 | 0.68 |  |
| planPasswordImport, 1,000 rows | 0.91 | 0.90 | 0.95 | 0.84 |  |
| a device's part of a setup: new, dealing, 3 shares | 0.20 | 0.19 | 0.20 | 0.20 |  |
| SetupSession.finalize | 0.10 | 0.10 | 0.10 | 0.10 |  |
| createVaultUnlocked | 0.55 | 0.53 | 0.54 | 0.56 |  |
| KeyShare.fromBytes | 0.83 | 0.84 | 0.84 | 0.85 |  |
| Vault.fromBytes | 0.58 | 0.53 | 0.58 | 0.55 |  |
| KeyShare.partialUnlock | 0.40 | 0.37 | 0.41 | 0.40 |  |
| Vault.unlock | 0.47 | 0.45 | 0.44 | 0.46 |  |
| Vault.sealEntry | 0.51 | 0.50 | 0.53 | 0.54 |  |
| Vault.unlock and the first reconcile, 1000 logins | 0.15 | 0.12 | 0.14 | 0.14 |  |
| reconcile again, nothing new, 1000 logins | 0.41 | 0.42 | 0.42 | 0.41 |  |
| lock: the end of a session that has read 1000 logins | 0.33 | 0.29 | 0.32 | 0.31 |  |
| VaultLog.fromBytes, 1000 logins | 0.69 | 0.65 | 0.68 | 0.64 |  |
| VaultLog.toBytes, 1000 logins | 0.45 | 0.47 | 0.45 | 0.45 |  |
| VaultLog.summary, 1000 logins | 0.37 | 0.34 | 0.35 | 0.35 |  |
| VaultLog.sketch, 1000 logins | 0.87 | 0.86 | 0.86 | 0.86 |  |
| VaultLog.fingerprint, 1000 logins | 0.89 | 0.82 | 0.90 | 0.88 |  |
| VaultLog.deltaPartsFor a new device, 1000 logins | 0.43 | 0.45 | 0.45 | 0.46 |  |
| VaultLog.apply to an empty log, 1000 logins | 0.26 | 0.25 | 0.26 | 0.26 |  |
| one save: UnlockedVault.sealEntry, 1000 logins | 0.55 | 0.55 | 0.54 | 0.54 |  |
| one save: reconcile with one login changed, 1000 logins | 0.46 | 0.45 | 0.45 | 0.45 |  |
| one save: VaultSlot.open, 1000 logins | 0.55 | 0.56 | 0.58 | 0.54 |  |
| one save: VaultSlot.seal, 1000 logins | 0.60 | 0.54 | 0.55 | 0.53 |  |
| one save: entryIndex of the new list, 1000 logins | 0.81 | 0.80 | 0.78 | 0.76 |  |
| one save, all of it, 1000 logins | 0.53 | 0.52 | 0.54 | 0.53 |  |
| EntryIndex.init, 1000 logins | 0.75 | 0.76 | 0.76 | 0.74 |  |
| EntryIndex.view, by name, 1000 logins | 0.57 | 0.48 | 0.56 | 0.50 |  |
| EntryIndex.view, by date, 1000 logins | 0.74 | 0.73 | 0.77 | 0.73 |  |
| EntryIndex.view, a search, 1000 logins | 0.58 | 0.49 | 0.60 | 0.49 |  |
| EntryIndex.view, "a" typed, 1000 logins | 0.40 | 0.34 | 0.40 | 0.33 |  |
| EntryIndex.view, "mail" typed, 1000 logins | 0.42 | 0.40 | 0.41 | 0.38 |  |
| EntryIndex.view, "amber" typed, 1000 logins | 0.34 | 0.32 | 0.38 | 0.30 |  |
| lock: the end of an EntryIndex, 1000 logins | 0.09 | 0.11 | 0.09 | 0.10 |  |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 0.66 | 0.61 | 0.65 | 0.59 |  |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 0.92 | 0.92 | 0.91 | 0.86 |  |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 0.67 | 0.65 | 0.65 | 0.67 |  |
| QuickStore.get, 1000 logins | 0.06 | 0.07 | 0.06 | 0.07 |  |
| QuickStore.find, 1000 logins | 0.06 | 0.06 | 0.06 | 0.07 |  |
| QuickStore.toBytes, 1000 logins | 0.49 | 0.54 | 0.51 | 0.50 | slower, own |
| lock: QuickKeyMemo.clear, 1000 logins | 0.08 | 0.07 | 0.08 | 0.07 |  |
| Vault.unlock and the first reconcile, 10000 logins | 0.14 | 0.12 | 0.13 | 0.14 |  |
| reconcile again, nothing new, 10000 logins | 0.60 | 0.58 | 0.58 | 0.58 |  |
| lock: the end of a session that has read 10000 logins | 0.57 | 0.70 | 0.56 | 0.54 | slower, own |
| VaultLog.fromBytes, 10000 logins | 0.80 | 0.76 | 0.80 | 0.75 |  |
| VaultLog.toBytes, 10000 logins | 0.63 | 0.62 | 0.62 | 0.62 |  |
| VaultLog.summary, 10000 logins | 0.44 | 0.42 | 0.42 | 0.43 |  |
| VaultLog.sketch, 10000 logins | 0.75 | 0.78 | 0.78 | 0.80 |  |
| VaultLog.fingerprint, 10000 logins | 0.53 | 0.52 | 0.55 | 0.53 |  |
| VaultLog.deltaPartsFor a new device, 10000 logins | 0.78 | 0.80 | 0.80 | 0.80 |  |
| VaultLog.apply to an empty log, 10000 logins | 0.32 | 0.31 | 0.32 | 0.30 |  |
| one save: UnlockedVault.sealEntry, 10000 logins | 0.61 | 0.58 | 0.59 | 0.61 |  |
| one save: reconcile with one login changed, 10000 logins | 0.60 | 0.61 | 0.62 | 0.58 |  |
| one save: VaultSlot.open, 10000 logins | 0.40 | 0.41 | 0.42 | 0.45 |  |
| one save: VaultSlot.seal, 10000 logins | 0.45 | 0.40 | 0.41 | 0.42 |  |
| one save: entryIndex of the new list, 10000 logins | 0.55 | 0.54 | 0.54 | 0.52 |  |
| one save, all of it, 10000 logins | 0.56 | 0.56 | 0.56 | 0.56 |  |
| EntryIndex.init, 10000 logins | 0.64 | 0.65 | 0.66 | 0.66 |  |
| EntryIndex.view, by name, 10000 logins | 0.41 | 0.39 | 0.40 | 0.35 |  |
| EntryIndex.view, by date, 10000 logins | 0.52 | 0.40 | 0.51 | 0.42 |  |
| EntryIndex.view, a search, 10000 logins | 0.22 | 0.17 | 0.24 | 0.16 |  |
| EntryIndex.view, "a" typed, 10000 logins | 0.30 | 0.29 | 0.30 | 0.27 |  |
| EntryIndex.view, "mail" typed, 10000 logins | 0.35 | 0.33 | 0.36 | 0.34 |  |
| EntryIndex.view, "amber" typed, 10000 logins | 0.17 | 0.17 | 0.17 | 0.16 |  |
| lock: the end of an EntryIndex, 10000 logins | 0.07 | 0.07 | 0.06 | 0.07 |  |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 0.56 | 0.52 | 0.54 | 0.51 |  |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 0.99 | 0.96 | 0.99 | 0.99 |  |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 0.69 | 0.68 | 0.72 | 0.72 |  |
| QuickStore.get, 10000 logins | 0.01 | 0.01 | 0.01 | 0.01 |  |
| QuickStore.find, 10000 logins | 0.01 | 0.01 | 0.01 | 0.01 |  |
| QuickStore.toBytes, 10000 logins | 0.66 | 0.74 | 0.57 | 0.60 | slower, own |
| lock: QuickKeyMemo.clear, 10000 logins | 0.08 | 0.08 | 0.11 | 0.12 |  |
| a session of two devices, both sides | 0.64 | 0.58 | 0.62 | 0.61 |  |
| SecureSession.seal and open, 900 KB | 0.68 | 0.75 | 0.65 | 0.65 | slower, own |
| an SSH signature by two devices: sign, cosign, finish | 0.49 | 0.51 | 0.49 | 0.49 |  |
| sealEmergencyKey | 0.99 | 1.00 | 1.06 | 1.03 | over 1.00, own; over 1.00, clang |
| emergencyGalleryPicture, 1024 x 1024 | 0.84 | 0.81 | 0.86 | 0.89 |  |
| HiddenPicture.hide, 1024 x 1024 | 1.11 | 1.14 | 1.14 | 1.11 | over 1.00, own; over 1.00, clang |
| EmergencyKey.fromPicture | 1.07 | 1.02 | 1.01 | 1.03 | over 1.00, own; over 1.00, clang |
