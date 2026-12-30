// kinds <versions> <seeds>: what else a vault is carried by. Each both ways, the released version giving and Blood taking, then the other way round:
//   the emergency code and the picture key, a backup (merged into a vault, restored on a new device, the CSV), a passkey, a member's share, automatic sync.
// large <version> <logins>: one vault of that many, opened, changed and taken back, by a link too.
import java.io.File
import java.util.Random

private fun story(a: Version, b: Version, seed: Long) {
    val at = "seed $seed, ${a.name} to ${b.name}"; val net = Net(); val name = "kinds $seed"
    val before = good to wrong; val t0 = System.nanoTime()
    val d = a.call("device", "Giver", net)!!
    // The picture key takes seconds: for one seed in four.
    val pic = seed % 4 == 1L && System.getenv("NO_PICTURE") == null
    val made = a.map("solo", d, name, PASS, pic); val code = made["code"] as String
    a.call("fill", d, seed, 15); a.call("quick", d); a.call("lock", d)
    val kept = a.map("export", d); val lost = mutableListOf<String>()
    fun copy(v: Version) = v.call("import", "Copy", net, kept, lost)!!
    Clock.stand()
    val x = copy(a); val sx = a.call("open", x, a.call("key", code, PASS), name)!!; val want = a.text("dump", sx)

    // The keys: the code's text and the picture's PNG, each read by the other version.
    if (pic) {
        val y = copy(b); val got = b.text("dump", b.call("open", y, b.call("keyOfPicture", made["png"]), name)!!); b.call("lock", y)
        compared("$at: opened with the picture key", want, got, VOLATILE + PORTED)
    }
    // A backup with its files, restored on a new device by the code and the picture key; and merged into the same vault on another device.
    val backup = a.call("backup", sx, true) as ByteArray
    if (pic) {
        val n = b.call("device", "New", net)!!
        b.call("restoreNew", n, backup, b.call("key", code, PASS), b.call("keyOfPicture", made["png"]), name, "another passphrase 7")
        val got = b.text("dump", b.call("session", n)!!); b.call("lock", n)
        compared("$at: a backup restored on a new device", want.filterKeys(::ofVault), got.filterKeys(::ofVault), VOLATILE + PORTED)
    }
    Clock.run()
    val z = copy(b); val sz = b.call("open", z, b.call("key", code, PASS), name)!!
    repeat(5) { b.call("step", sz, Random(seed + it), 0L) }
    val mine = b.call("ids", sz) as List<*>; val had = b.call("logins", sz) as Map<*, *>
    a.call("step", sx, Random(seed), 0L)
    b.call("restore", sz, a.call("backup", sx, true))
    val now = (b.call("ids", sz) as List<*>).toSet()
    // A login that is there twice becomes one, with what both had.
    val has = b.call("passwords", sz) as Set<*>
    for (x in mine) check(x in now || x in had && had[x] in has) { "$at: a backup merged in took an entry away: $x" }
    // Back again, and then both must have the same.
    a.call("restore", sx, b.call("backup", sz, true)); b.call("restore", sz, a.call("backup", sx, true))
    check(a.call("fingerprint", sx) == b.call("fingerprint", sz)) { "$at: backups both ways do not end in one log" }
    compared("$at: after backups both ways", a.text("dump", sx), b.text("dump", sz), OWN)
    a.call("lock", x); b.call("lock", z)

    // A passkey made while locked by the one, used to sign in by the other.
    val p = a.call("import", "Copy", net, kept, lost)!!
    val pk = a.call("createPasskey", p, "passkey$seed.example")
    val q = b.call("import", "Copy", net, a.map("export", p), lost)!!
    check(b.call("passkeys", q, "passkey$seed.example") == listOf(pk)) { "$at: the passkey made while locked is another there" }
    check(b.call("signIn", q, "passkey$seed.example") == true) { "$at: its signature does not verify" }

    // A member: a vault on two devices, one of each version, shares; a device of the other version is the guest. It gets what is shared, saves, and the
    // owner takes that in. (Two devices: the Kotlin of 26.6 to 26.8, and of 3f6bfc16, refuses a package from a vault on one: "bad package". 26.9 mended it.)
    val o = a.call("device", "Owner", net)!!; val o2 = b.call("device", "Owner 2", net)!!
    val two = listOf(Dev(a, "Owner", net).also { it.d = o }, Dev(b, "Owner 2", net).also { it.d = o2 })
    val r0 = setup(two, "shared $seed"); check(ok(r0)) { "$at: setup for the share: ${says(r0)}" }; lockAll(two)
    val r1 = run("hostUnlock", "unlock", two[0], listOf(two[1]), "shared $seed")
    check(ok(r1) && a.call("adopt", o, r1[0]) == true && b.call("adopt", o2, r1[1]) == true) { "$at: unlock for the share: ${says(r1)}" }
    val so = a.call("session", o)!!
    a.call("many", so, seed, 25); a.call("shareLogins", so, true)
    val m = b.call("device", "Member", net)!!
    fun scan(first: Boolean): Boolean {
        val h = a.call("hostShare", o); val qr = a.call("code", o, "unlock") as String? ?: return check2(false) { "$at: no share code" }
        val g = b.call("shareScan", m, qr)
        if (first) { a.call("asked", o); a.call("answerShare", o, true) }
        val r = listOf(a.map("outcome", h), b.map("outcome", g))
        return check2(r[0]["kind"] == "SharedWith" && r[1]["kind"] == "SharedBy") { "$at: share: ${says(r)}" }
    }
    fun given(what: String) { val w = a.call("shares", so) as List<*>; val g = b.call("given", m) as List<*>
        check(w.size > 5 && w == g) { "$at: $what is not what the owner shares: ${w.size} and ${g.size}\n   ${short((w - g.toSet()).toString())}\n   ${short((g - w.toSet()).toString())}" } }
    if (scan(true)) {
        check(b.call("isMember", m) == true) { "$at: not a member after the share" }
        given("what the member has")
        b.call("saveLocked", m, "member$seed.example", "guest", "saved by the member")
        repeat(3) { a.call("step", so, Random(seed + 9 + it), 0L) }
        if (scan(false)) {
            check((a.call("logins", so) as Map<*, *>).values.contains("saved by the member")) { "$at: the member's save did not reach the owner" }
            if (scan(false)) given("the second package")
        }
        a.call("removeMembers", so)
        val h = a.call("hostShare", o); val g = b.call("shareScan", m, a.call("code", o, "unlock")); a.call("asked", o); a.call("answerShare", o, false)
        val r = b.map("outcome", g); a.call("cancel", o); a.map("outcome", h)
        check(r["kind"] in setOf("NoLongerShared", "NotShared") && (r["kind"] == "NotShared" || b.call("isMember", m) == false)) { "$at: a member that was removed: ${says(listOf(r))}" }
    }
    b.call("lock", o2)
    a.call("lock", o)
    net.close()
    println("$at: ${good - before.first} compared, ${wrong - before.second} wrong; ${(System.nanoTime() - t0) / 1_000_000} ms")
}
/** Of the vault itself, not of the device that opens it. */
private fun ofVault(k: String) = !k.startsWith("slot.") && !k.startsWith("activity") && !k.startsWith("devices") && !k.startsWith("behind") && !k.startsWith("usage") && !k.startsWith("recent") && !k.startsWith("lastUsed")

fun kinds(dir: File, names: List<String>, seeds: LongRange) {
    // `blood`, or `pin`, 3f6bfc16's own Rust: to see whose a difference is.
    val all = versions(dir, names); val b = all.getValue(names.last())
    for (n in names.dropLast(1)) for (s in seeds) for ((x, y) in listOf(all.getValue(n) to b, b to all.getValue(n)))
        try { story(x, y, s) } catch (e: Throwable) { Clock.run(); check(false) { "seed $s, ${x.name} to ${y.name}: $e at ${e.stackTrace.take(5)}" } }
}

fun large(dir: File, n: String, logins: Int) {
    val all = versions(dir, listOf(n, "blood")); val a = all.getValue(n); val b = all.getValue("blood"); val net = Net()
    fun <T> timed(what: String, f: () -> T): T { val t = System.nanoTime(); val r = f(); println("  $what: ${(System.nanoTime() - t) / 1_000_000} ms"); return r }
    val d = a.call("device", "Big", net)!!; val code = a.map("solo", d, "big", PASS)["code"] as String
    timed("$n makes $logins logins") { a.call("many", a.call("session", d), 1L, logins) }
    a.call("fill", d, 3L, 50); a.call("quick", d); a.call("lock", d)
    val kept = a.map("export", d); val ka = a.call("key", code, PASS); val kb = b.call("key", code, PASS)
    Clock.stand()
    val x = a.call("import", "Big", net, kept, mutableListOf<String>())!!; val y = b.call("import", "Big", net, kept, mutableListOf<String>())!!
    val sx = timed("$n opens it") { a.call("open", x, ka, "big")!! }; val sy = timed("Blood opens it") { b.call("open", y, kb, "big")!! }
    println("  ${a.call("count", sx)} entries, ${(kept["file:slots"] as Map<*, *>).values.maxOf { (it as ByteArray).size }} bytes the largest slot")
    compared("large: opened by Blood", a.text("dump", sx), b.text("dump", sy), VOLATILE + PORTED)
    Clock.run()
    // Two devices from here on: the same vault, changed on both, then brought together.
    val r = Random(5); repeat(40) { b.call("step", sy, r, 0L); a.call("step", sx, r, 0L) }
    timed("Blood takes what $n changed") { for (p in a.list("bySketch", sx, b.call("sketch", sy), "l")) b.call("take", sy, p); b.call("settle", sy) }
    timed("$n takes what Blood changed") { for (p in b.list("bySummary", sy, a.call("summary", sx))) a.call("take", sx, p); a.call("settle", sx) }
    repeat(3) { for (p in a.list("bySummary", sx, b.call("summary", sy))) b.call("take", sy, p); b.call("settle", sy); for (p in b.list("bySummary", sy, a.call("summary", sx))) a.call("take", sx, p); a.call("settle", sx) }
    check(a.call("fingerprint", sx) == b.call("fingerprint", sy)) { "large: they do not agree" }
    @Suppress("UNCHECKED_CAST") for ((p, sp, q, sq) in listOf(listOf(a, sx, b, sy), listOf(b, sy, a, sx))) for (id in (p as Version).call("missing", sp) as List<String>) p.call("putBlob", sp, id, (q as Version).call("blob", sq, id))
    compared("large: after both changed it", a.text("dump", sx), b.text("dump", sy), OWN)
    b.call("lock", y); a.call("lock", x)
    val z = a.call("import", "Big", net, b.map("export", y), mutableListOf<String>())!!
    Clock.stand(); val back = a.text("dump", a.call("open", z, ka, "big")!!); val held = b.text("dump", b.call("open", y, kb, "big")!!); Clock.run()
    compared("large: going back", held, back, VOLATILE + PORTED)
}
