#!/usr/bin/env python3
# del.py ROOT RULE: deletes RULE's old code and switch
import re,sys
R=sys.argv[1]+'/'; rule=sys.argv[2]
def rd(f): return open(R+f).read()
def wr(f,s): open(R+f,'w').write(s)
def sub(f,*pairs):
    s=rd(f)
    for a,b in pairs:
        assert s.count(a)==1,(f,a,s.count(a)); s=s.replace(a,b)
    wr(f,s)
def cut(f,a,b,keep=''):
    s=rd(f); assert s.count(a)==1,(f,a,s.count(a)); i=s.index(a); j=len(s) if b is None else s.index(b,i+len(a)); s=s[:i]+keep+s[j:]
    wr(f,s if b else s.rstrip()+'\n')
E='android/vault/src/main/java/com/vulti/engine/'; A='apple/Shared/Core/'; H='apple/Harness/'; D='desktop/src/test/kotlin/com/vulti/desktop/core/SmallRulesTest.kt'
def flags():
    for m in('on','off'):
        f=f'android/vault/src/rust/{m}/RustCore.kt'; s=rd(f); s,n=re.subn(rf'^    /\*\*.*\*/\n    (const )?val {rule}\b.*\n','',s,flags=re.M); assert n==1; wr(f,s)
    f=A+'QuickTier.swift'; s=rd(f); s,n=re.subn(rf'^    ///.*\n    static let {rule} = sites\n','',s,flags=re.M); assert n==1; wr(f,s)
def unimport(f,names):
    s=rd(f)
    for n in names:
        l=f'import uniffi.vulti_ffi.{n}\n'; assert l in s,n
        assert not re.search(rf'\b{n}\b',s.replace(l,'')),(f,n); s=s.replace(l,'')
    wr(f,s)
flags()
if rule=='limits':
    f=E+'GetThrottle.kt'
    cut(f,'/** The rule as it was written here, for [RustCore.limits] off. */',None)
    sub(f,('(if (RustCore.limits) getRefused(stored(), clock()) else GetThrottleBefore.refused(stored(), clock())) ?: return false','getRefused(stored(), clock()) ?: return false'),
        ('if (RustCore.limits) getTurn(stored(), clock()) else GetThrottleBefore.turn(stored(), clock())','getTurn(stored(), clock())'),
        ('''fun record(found: Boolean) =
        store(if (RustCore.limits) getUsed(stored(), clock(), found) else GetThrottleBefore.used(stored(), clock(), found))''','fun record(found: Boolean) = store(getUsed(stored(), clock(), found))'),
        ('import kotlin.math.max\nimport kotlin.math.min\n',''),('import uniffi.vulti_ffi.GetTurn\n',''))
    f=A+'GetThrottle.swift'
    cut(f,'/// The rule as it was written here, for `RustCore.limits` off.',None)
    sub(f,('(RustCore.limits ? getTurn : GetThrottleBefore.turn)(load(), clock())','getTurn(stored: load(), now: clock())'),
        ('(RustCore.limits ? getRefused : GetThrottleBefore.refused)(load(), clock())','getRefused(stored: load(), now: clock())'),
        ('(RustCore.limits ? getUsed : GetThrottleBefore.used)(load(), clock(), found)','getUsed(stored: load(), now: clock(), found: found)'))
    cut(H+'FillTest.swift',"        // The core's rule and the Swift there was: the same state",'        // Through the quick tier')
    cut(D,'    // limits\n','    // joins\n','''    // limits
    @Test fun aStoredNumberThatIsNoneLiftsNoLimit() {
        var kept = "NaN NaN 0.0"
        val t = GetThrottle({ kept }, { kept = it }, { 1.0 })
        repeat(5) { t.record(false) }
        assertEquals(600, t.waitSeconds())
    }

''')
    sub(D,)
if rule=='joins':
    f=E+'JoinProgress.kt'
    cut(f,'/** The same as it was written here, for [RustCore.joins] off. */',None)
    cut(f,'            if (RustCore.joins) {\n','        }\n\n        /** Trimmed','''            val sent = m.entries.mapNotNull { (k, v) -> if (k is String && v is String) k to v else null }.toMap()
            return deviceNames(sent).mapKeys { it.key.toInt() }
''')
    sub(f,('(if (RustCore.joins) joinSteps(run) else JoinBefore.steps(run)).map','joinSteps(run).map'),
        ('if (RustCore.joins) s?.let(::deviceName) else JoinBefore.clean(s)','s?.let(::deviceName)'),('import uniffi.vulti_ffi.JoinStep\n',''))
    f=A+'JoinProgress.swift'
    cut(f,'/// The steps as they were worked out here',None)
    cut(f,'        if RustCore.joins { return deviceNames','    }\n}\n','        return deviceNames(sent: d.compactMapValues { $0 as? String })\n')
    sub(f,('(RustCore.joins ? joinSteps(run: run) : JoinBefore.steps(run)).map','joinSteps(run: run).map'))
    cut(A+'Identity.swift','        // Not `RustCore.joins`','    }\n}\n','        s.flatMap { deviceName(sent: $0) }\n')
    f=H+'JoinStepsTest.swift'
    cut(f,"        // The core's steps and the Swift there was",'        let sent = [')
    sub(f,('[1: "Mac", 3: "Jo\'s iPhone"] && deviceNames(sent: sent) == [1: "Mac", 3: "Jo\'s iPhone"],','[1: "Mac", 3: "Jo\'s iPhone"],'),
        ('        // Where they differ: an id only as it is written, and a name of so many characters, whatever they are made of.\n','        // An id only as it is written, and a name of so many characters, whatever they are made of.\n'),
        ('''        check(deviceName(sent: long)?.unicodeScalars.count == 64 && DeviceNames.cleanBefore(long) == long,
''','''        check(DeviceNames.clean(long)?.unicodeScalars.count == 64,
'''))
    cut(D,'    // joins\n','    // items\n','''    // joins
    @Test fun aSentNameIsCutBetweenCharacters() {
        val key = "a".repeat(63) + "\\uD83D\\uDD11" // its 64th character is two of Kotlin's
        assertEquals(key, JoinProgress.clean(key))
        assertEquals("x".repeat(64), JoinProgress.clean("x".repeat(70)))
        assertNull(JoinProgress.clean("  "))
        assertEquals(mapOf(1 to "Mac"), JoinProgress.parse(mapOf("1" to " Mac ", "4" to "x", "2" to "", "3" to 5)))
    }

''')
if rule=='items':
    f=E+'Items.kt'
    cut(f,'/** The rules as they were written here, for [RustCore.items] off. */',None)
    sub(f,('if (RustCore.items) cardLastFour(number) else ItemsBefore.lastFour(number)','cardLastFour(number)'),
        ('        if (!RustCore.items) return ItemsBefore.title(item)\n',''),
        ('''    private fun draft(kind: String, title: String, folder: String, keys: List<String>): ItemDraft =
        if (RustCore.items) itemDraft(kind, title, folder, keys) else ItemsBefore.draft(kind, title, folder, keys)

''',''),('draft(kind, title, folder, emptyList())','itemDraft(kind, title, folder, emptyList())'),('draft(item.kind, title, "", keys)','itemDraft(item.kind, title, "", keys)'))
    unimport(f,['ItemDraft','folderPath','itemTitle'])
    f=A+'Items.swift'
    cut(f,'/// The rules as they were written here, for `RustCore.items` off.',"/// A date field's value (`ItemField.date`)")
    cut(f,'    private static func form(',"    /// A new item entry" if "    /// A new item entry" in rd(f) else '    ///')
    sub(f,('RustCore.items ? cardLastFour(number: number) : ItemsBefore.lastFour(number)','cardLastFour(number: number)'),
        ('        guard RustCore.items else { return title(item) }\n',''),
        ('form(kind, title, folder: folder)','itemDraft(kind: kind, title: title, folder: folder, keys: [])'),('form(old.kind, title, keys: keys)','itemDraft(kind: old.kind, title: title, folder: "", keys: keys)'))
    sub(A+'HeldList.swift',('''        if RustCore.items {
            for word in Items.kinds.flatMap({ $0.types + [$0.name] }) where say(word) != word { words[word] = say(word) }
        }
''','''        for word in Items.kinds.flatMap({ $0.types + [$0.name] }) where say(word) != word { words[word] = say(word) }
'''))
    f=H+'ItemsTest.swift'
    cut(f,'    /// The core\'s rules beside the ones that were written in Swift.','        let own = itemName','''    /// What a card's last four are, and which names are words of the core.
    static func rules() {
        check(cardLastFour(number: "4111 1111 1111 4242²") == "4242" && cardLastFour(number: "4111 42").isEmpty,
              "last four: a small raised 2 is no digit of a card, and a short number has none")
''')
    sub(f,('        before()\n','        rules()\n'))
    cut(D,'    // items\n','    // roster\n')
if rule=='cards':
    f='android/vault/src/main/java/com/vulti/app/CardScan.kt'
    cut(f,'/** The parser as it was written here, for [RustCore.cards] off. */',None)
    sub(f,('        if (!RustCore.cards) return CardScanBefore.read(lines)\n',''),('import com.vulti.engine.RustCore\n',''))
    f=A+'CardScan.swift'
    cut(f,'/// The parser as it was written here, for `RustCore.cards` off.',None)
    sub(f,('        guard RustCore.cards else { return CardScanBefore.read(lines) }\n',''))
    f=H+'CardScanTest.swift'
    cut(f,"        // The core's parser and the Swift there was.",'        check(readCardFront(lines: ["12 34"')
    sub(f,('        // Where they differ: a number that is no letter is none, and 𝟜 is no digit.\n        check(readCardFront(lines: ["ⅧⅧ ⒶⒷ"]).cardholder == nil && CardScanBefore.read(["ⅧⅧ ⒶⒷ"]).cardholder != nil,','        check(CardScan.read(["ⅧⅧ ⒶⒷ"]).cardholder == nil,'))
    f='android/vault/src/test/java/com/vulti/app/CardScanTest.kt'
    cut(f,"    /** The core's parser and the Kotlin there was. */",'    @Test fun front','''    @Test fun aLetterWithItsAccentApartIsALetter() {
        assertEquals("ZOE\\u0308 SMITH", CardScan.read(listOf("ZOE\\u0308 SMITH")).cardholder)
    }

''')
    sub(f,('import uniffi.vulti_ffi.readCardFront\n',''))
if rule=='roster':
    f=E+'Repin.kt'; s=rd(f)
    s=s.replace('        if (RustCore.roster) try {','        try {'); i=s.index('        } else {\n            val kept'); j=s.index('        return roster + (id to pin)'); s=s[:i]+'        }\n'+s[j:]
    s=s.replace('''        val kept = roster[id] ?: return false
        return if (RustCore.roster) pinRefreshed(kept, pin) else Pins.valid(pin) && !kept.contentEquals(pin) && Pins.same(kept, pin)
''','''        val kept = roster[id] ?: return false
        return pinRefreshed(kept, pin)
''')
    s=s.replace('''        if (RustCore.roster) pinToRefresh(ids(roster), id.toUByte(), pin)
        else changed(roster, id, pin) && try { entry(roster, id, pin); true } catch (e: Refused) { false }
''','''        pinToRefresh(ids(roster), id.toUByte(), pin)
'''); assert 'RustCore' not in s; wr(f,s)
    f=E+'IdentityCheck.kt'
    cut(f,'        if (RustCore.roster) return when','    }\n\n    /** The line the app shows','''        return when (checkOwnIdentity(own, roster.values.toList())) {
            OwnIdentityCheck.SAME -> Result.OK
            OwnIdentityCheck.KEY_CHANGED -> Result.KEY_CHANGED
            OwnIdentityCheck.PQ_CHANGED -> Result.PQ_CHANGED
        }
''')
    f=A+'Identity.swift'
    cut(f,'        // Not `RustCore.roster`','    /// The line the app shows for a mismatch','''        switch checkOwnIdentity(own: own, pinned: pinned.map { [$0] } ?? []) {
        case .same: return .ok
        case .keyChanged: return .keyChanged
        case .pqChanged: return .pqChanged
        }
    }

''')
    f=A+'Refresh.swift'
    cut(f,'        if RustCore.roster {\n','        var r = roster\n','''        do { try pinAllowed(roster: roster, id: id, pin: pin) } catch {
            switch error as? PinRefused {
            case .NotThisVault: throw RefreshError.notThisVault
            case .Malformed: throw ProtocolError.malformed("identity")
            default: throw RefreshError.newKey
            }
        }
''')
    sub(f,('RustCore.roster ? pinRefreshed(kept: kept, pin: pin) : Pin.valid(pin) && kept != pin && Pin.same(kept, pin)','pinRefreshed(kept: kept, pin: pin)'),
        ('''        RustCore.roster ? pinToRefresh(roster: roster, id: id, pin: pin)
            : changed(roster, id: id, pin: pin) && (try? entry(roster, id: id, pin: pin)) != nil
''','''        pinToRefresh(roster: roster, id: id, pin: pin)
'''))
    f=H+'RefreshTest.swift'
    cut(f,'    /// The core\'s rules beside the ones that were written in Swift.','        let roster: [UInt8: Data] = [1: pin(1, 1)','''    /// Which pins are refreshed, apart from the sessions.
    static func rules() {
        func pin(_ ec: UInt8, _ pq: UInt8, _ length: Int = Pin.fullLength) -> Data {
            Data((0..<length).map { $0 == 0 ? 4 : $0 < Pin.ecLength ? ec : pq })
        }
''')
    sub(f,('        before()\n','        rules()\n'))
    cut(D,'    // roster\n','    // codes\n')
if rule=='codes':
    f=E+'CodeImport.kt'
    cut(f,'/** The same as it was written here, for [RustCore.codes] off. */',None)
    sub(f,('''(if (RustCore.codes) try { readScannedCode(text) } catch (e: CodeScanException) { null }
            else CodeImportBefore.read(text)) ?: return null''','try { readScannedCode(text) } catch (e: CodeScanException) { return null }'),
        ('if (RustCore.codes) codesNotHeld(held, fresh).map { fresh[it.toInt()] } else CodeImportBefore.notHeld(held, fresh)','codesNotHeld(held, fresh).map { fresh[it.toInt()] }'),
        ('''if (RustCore.codes) codeImportActions(entries, codes, choice.mapKeys { it.key.toUInt() }, guess = false)
            else CodeImportBefore.actions(entries, codes, choice)''','codeImportActions(entries, codes, choice.mapKeys { it.key.toUInt() }, guess = false)'),
        ('if (RustCore.codes) codeSite(issuer, guess = false) else CodeImportBefore.site(issuer)','codeSite(issuer, guess = false)'),
        ('parseCodeTransfer,\n// parseCodeExport','readScannedCode,\n// parseCodeExport'))
    unimport(f,['ImportedCodes','isCodeTransfer','parseCodeTransfer','parseOtpauth'])
    f=A+'PasswordImport.swift'
    cut(f,'/// The same as it was written here, for `RustCore.codes` off.\nenum CodeImportBefore',None)
    sub(f,('try RustCore.codes ? readScannedCode(text: text) : CodeImportBefore.read(text)','try readScannedCode(text: text)'),
        ('RustCore.codes ? codesNotHeld(held: held, fresh: fresh).map { fresh[Int($0)] } : CodeImportBefore.notHeld(held, fresh)','codesNotHeld(held: held, fresh: fresh).map { fresh[Int($0)] }'),
        ('RustCore.codes ? codeSite(issuer: issuer, guess: true) : CodeImportBefore.site(issuer)','codeSite(issuer: issuer, guess: true)'),
        ('        guard RustCore.codes else { return CodeImportBefore.actions(entries, codes, choice: choice) }\n',''))
    f=H+'ImportTest.swift'
    sub(f,('the core\'s rule and the Swift one.\n    static func codes()','where each goes.\n    static func codes()'),
        ('''            check(now == CodeImportBefore.actions([jo, al, has], codes, choice: choice) && now[0]''','''            check(now[1] == (choice[1] == al.id ? .attach(entryId: al.id) : .newLogin(site: "github.com")) && now[0]'''),
        ('now[3] == .nothing, "codes: placed alike by the core\'s rule and the Swift one")','now[3] == .nothing, "codes: each onto its login, the chosen one or a new one")'),
        (' && CodeImportBefore.notHeld(codes, again) == [again[1]], "codes',', "codes'),
        ('''        check(try readScannedCode(text: " \\(one)\\n") == CodeImportBefore.read(one), "codes: a link read alike")
''','''        check(try readScannedCode(text: " \\(one)\\n").codes == [parseOtpauth(uri: one)], "codes: a link is read")
'''),
        ('''        for text in ["hello", "otpauth://totp/x", "otpauth-migration://offline?data=%"] {
            func failure(_ read: (String) throws -> ImportedCodes) -> CodeScanError? { do { _ = try read(text); return nil } catch { return error as? CodeScanError } }
            check(failure { try readScannedCode(text: $0) } != nil && failure { try readScannedCode(text: $0) } == failure(CodeImportBefore.read),
                  "codes: what does not read is said alike")
        }
        // Where they differ: names''','''        for (text, said) in [("hello", .NoCode), ("otpauth://totp/x", .Link), ("otpauth-migration://offline?data=%", .Transfer)] as [(String, CodeScanError)] {
            do { _ = try readScannedCode(text: text); check(false, "codes: \\(said)") } catch { check(error as? CodeScanError == said, "codes: \\(said) is said") }
        }
        // Names'''),
        (' && CodeImportBefore.notHeld([], two).count == 1, "codes',', "codes'))
    s=rd(D); i=s.index('    // codes\n')
    s=s[:i]+'''    // codes
    @Test fun whatDoesNotReadIsNoCode() {
        for (t in listOf("hello", "otpauth://totp/x", "otpauth-migration://offline?data=%"))
            assertNull(CodeImport.scan(CodeImport.Gathered(), t))
        assertNotEquals(codeSite("GitHub", true), codeSite("GitHub", false), "a new login's site is guessed on Apple's only")
    }
}
'''
    s=s.replace('import kotlin.random.Random\n','').replace('import kotlin.test.assertFalse\n','').replace('import kotlin.test.assertTrue\n','').replace('/** The small rules the core has taken over, beside the Kotlin there was ("...Before"), whichever is in use. */','/** The small rules the core has: what the apps make of them. */')
    wr(D,s)
