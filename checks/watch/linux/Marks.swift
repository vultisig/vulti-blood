// What the watch app has since 26.7: a phone in two vaults that this watch helps, over one session
// (Cosigner.swift, `CosignerServe.which`). In place of NoMarks.swift where the checkout has it.
import CryptoKit
import Foundation
import RustPhone

func released(_ id: UInt8) async throws {
    let toWatch = MemoryLink(), toPhone = MemoryLink(), phoneLink = WatchLink(toWatch), watchLink = WatchLink(toPhone)
    toWatch.to = watchLink; toPhone.to = phoneLink
    let room = Room(), store = CosignerStore(secrets: MemorySecrets()), me = SoftwareIdentity(), pin = try ownIdentity(identity: me)
    let watch = CosignWatch(link: watchLink, identity: { me }, store: store, radio: Radio(room: room), hooks: .init(
        ask: { _ in "Al's watch" }, joined: { if $0 == nil { room.ask("joined") } }, changed: {}, event: { room.event($0) }, foreground: { true }))
    let phone = Phone(phoneLink), home = try RustVault(), work = try RustVault(), ids = [id, id == 15 ? 6 : id + 1]
    for (v, (id, mark)) in zip([home, work], zip(ids, ["home", "work"])) {
        guard let j = try await phone.session(cosign: true, allowed: nil, raw: true) else { check(false, "two vaults: joining \(mark)"); return }
        let key = try await withTimeout(5) { try await j.box.next("cosign_hello") }.bytes("key")
        try j.send(["t": "cosign_enroll", "id": Int(id), "public": Wire.b64(v.publicShares), "parts": try v.parts(id, for: key).map(Wire.b64), "challenges": [Wire.b64(v.challenge)],
                    "owners": Wire.idMap([1: phone.core.identity]), "names": ["1": "Al's iPhone"], "vault_key": Wire.b64(v.vaultKey), "mark": mark,
                    "pieces": [["entry": "bank", "totp": code(id, mark == "home" ? "JBSWY3DP" : "MFRGGZDF")] as JSON]])
        _ = try await withTimeout(5) { try await j.box.next("cosign_saved") }
        // It takes no other offer before it is done with this one, which is a moment after it has said so.
        check(await eventually { room.asked.filter { $0 == "joined" }.count == (mark == "home" ? 1 : 2) }, "two vaults: joined \(mark)")
    }
    check(store.all().count == 2 && store.find(vaultKey: home.vaultKey)?.marks == ["home"], "two vaults: both kept, each with its mark")
    guard let s = try await phone.session(cosign: false, allowed: [pin], raw: true) else { check(false, "two vaults: a session"); return }
    for (v, id) in zip([home, work], ids) {
        let a = try await s.ask(["t": "cosign_unlock", "challenge": Wire.b64(v.challenge), "epoch": 0])
        check(try a.t == "cosign_partial" && v.opens(id, with: a.bytes("partial")), "two vaults: an unlock is answered for the vault whose challenge it is")
    }
    func secret(_ m: JSON) async throws -> String? { let a = try await s.ask(m); return (a["totp"] as? JSON)?["secret"] as? String }
    check(try await secret(["t": "cosign_code", "entry": "bank", "mark": "home"]) == "JBSWY3DP", "two vaults: a code of the first, by its mark")
    check(try await secret(["t": "cosign_code", "entry": "bank", "mark": "work"]) == "MFRGGZDF", "two vaults: a code of the second")
    check(try await secret(["t": "cosign_code", "entry": "bank"]) == nil, "two vaults: with no mark, and both have it: none")
    check(try await secret(["t": "cosign_code", "entry": "bank", "mark": "other"]) == nil, "two vaults: an unknown mark: none")
    let crossed = try await s.ask(["t": "cosign_unlock", "challenge": Wire.b64(home.challenge), "epoch": 0, "mark": "work"])
    check(crossed.t == "cosign_none" && crossed["reason"] as? String == "challenge", "two vaults: one's challenge under the other's mark is refused")
    try s.send(["t": "cosign_pieces", "vault_key": Wire.b64(work.vaultKey), "mark": "work", "pieces": [["entry": "shop", "totp": code(ids[1], "GEZDGNBV")] as JSON]])
    check(await eventually { store.find(vaultKey: work.vaultKey)?.pieces.keys.sorted() == ["shop"] } && store.find(vaultKey: home.vaultKey)?.pieces.keys.sorted() == ["bank"], "two vaults: pieces go to the vault they name")
    watch.stop(vaultKey: work.vaultKey)
    let left = try await withTimeout(5) { try await s.box.next("cosign_left") }
    check(left["mark"] as? String == "work" && store.all().count == 1 && store.find(vaultKey: home.vaultKey) != nil, "two vaults: stopping one says which, and keeps the other")
}
