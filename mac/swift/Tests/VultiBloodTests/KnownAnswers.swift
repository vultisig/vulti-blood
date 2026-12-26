// WRITTEN AND READ ONLY, NEVER COMPILED (../../README.md).
import VultiBlood
import XCTest

final class KnownAnswers: XCTestCase {
    func testInterface() throws {
        XCTAssertEqual(try VBMac.interfaceVersion(), 2)
    }

    /// RFC 6238's secret, at 59 seconds: 94287082.
    func testCode() throws {
        var t = try VBMac.totpFromSecret(secret: "gezd gnbv gy3t qojq gezd gnbv gy3t qojq", issuer: "", account: "")
        t.digits = 8
        let c = try VBMac.totpCode(totp: t, unixSeconds: 59)
        XCTAssertEqual(c.code, "94287082")
        XCTAssertEqual(c.period, 30)
        XCTAssertEqual(c.secondsRemaining, 1)
        t.piece = 1
        XCTAssertThrowsError(try VBMac.totpCode(totp: t, unixSeconds: 59)) {
            XCTAssertEqual($0 as? VBMac.MacError, .needsSecondDevice)
        }
    }

    func testPasswords() throws {
        let style = try VBMac.defaultPasswordStyle()
        XCTAssertEqual(style, VBMac.PasswordStyle(words: 3, digits: true, special: true))
        XCTAssertNotEqual(try VBMac.generatePassword(style: style), try VBMac.generatePassword(style: style))
        XCTAssertThrowsError(try VBMac.generatePassword(style: .init(words: 1, digits: true, special: true)))
    }

    func testHealth() throws {
        func login(_ id: String, _ password: String) -> VBMac.HealthEntry {
            .init(id: id, host: "bank.com", username: id, password: password, createdAt: 1, updatedAt: 1, deleted: false,
                  retiredAt: 0, file: false, totp: true, secondFactor: false, replacedAt: nil)
        }
        let r = try VBMac.passwordHealth(entries: [login("a", "password"), login("b", "password")], now: 2, ranges: [], usage: [])
        XCTAssertEqual(r.checked, 2)
        XCTAssertEqual(r.logins.map(\.reused), [2, 2])
        // The start of SHA-1("password").
        XCTAssertEqual(try VBMac.breachPrefixes(entries: [login("a", "password")]), ["5BAA6"])
        XCTAssertNil(try VBMac.changePasswordUrl(host: ""))
    }

    func testFiles() throws {
        XCTAssertEqual(try VBMac.folderPath(folder: "  Taxes / /2025/"), "Taxes/2025")
        XCTAssertEqual(try VBMac.fileBlobId(blob: Data()), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        let file = Data("made up".utf8), sealed = try VBMac.sealFile(plaintext: file)
        XCTAssertEqual(sealed.blob.count, file.count + 40)
        var ref = VBMac.FileRef(label: "", name: "", mime: "", size: UInt64(file.count), blob: sealed.blobId, key: sealed.key, folder: "")
        XCTAssertEqual(try VBMac.openFile(file: ref, blob: sealed.blob), file)
        ref.size += 1
        XCTAssertThrowsError(try VBMac.openFile(file: ref, blob: sealed.blob)) {
            XCTAssertEqual($0 as? VBMac.MacError, .other(reason: "decryption failed"))
        }
    }

    func testObject() throws {
        let session = try VBMac.setupSessionTwoDevices(deviceId: 1, context: Data("made up".utf8))
        XCTAssertEqual(try VBMac.setupSessionMembers(session: session), Data([1, 2, 4]))
        XCTAssertTrue(try VBMac.objectEnd(object: session))
        XCTAssertThrowsError(try VBMac.setupSessionMembers(session: session))
        XCTAssertThrowsError(try VBMac.keyShareFromBytes(bytes: Data([1])))
    }
}
