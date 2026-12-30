// The Kotlin runner: one answer a line for the cases of ../src/lib.rs, by the
// engine and CardScan.kt it is built with.
//   run CASES ANSWERS | bench
import com.vulti.app.CardScan
import com.vulti.engine.*
import java.io.File
import uniffi.vulti_ffi.*

fun text(h: String) = ByteArray(h.length / 2) { h.substring(2 * it, 2 * it + 2).toInt(16).toByte() }.toString(Charsets.UTF_8)
fun hx(s: String) = s.toByteArray(Charsets.UTF_8).joinToString("") { "%02x".format(it) }
fun list(f: String) = if (f == "-") emptyList() else f.split(',')
fun num(h: String) = Double.fromBits(java.lang.Long.parseUnsignedLong(h, 16))
fun bits(d: Double) = java.lang.Long.toHexString(d.toRawBits())
fun pin(s: String): ByteArray {
    val (ec, pq, len, first) = s.split('.').map { it.toInt() }
    return ByteArray(len) { (if (it == 0) first else if (it < 65) ec else pq).toByte() }
}

fun limit(f: List<String>): String {
    var kept: String? = if (f[1] == "-") null else f[1].split(':').joinToString(" ") { num(it).toString() }
    var now = 0.0
    val t = GetThrottle({ kept }, { kept = it }, { now })
    return list(f[2]).joinToString(";") { op ->
        val (at, what) = op.split(':'); now = num(at)
        val r = when (what) { "c" -> t.waitSeconds().toString(); "l" -> if (t.shouldLogRefusal()) "1" else "0"; else -> { t.record(what == "f"); "" } }
        r + "/" + kept!!.split(' ').joinToString(":") { bits(it.toDouble()) }
    }
}

fun names(f: String) = list(f).associate { it.split(':').let { (i, n) -> i.toInt() to text(n) } }

fun steps(f: List<String>): String = JoinProgress(names(f[1]), if (f[3] == "-") null else f[3].toInt(), f[4] == "1", f[6].toInt(),
    list(f[5]).map { it.toInt() }, names(f[2]), if (f[7] == "-") null else f[7].split(':').let { it[0].toInt() to it[1].toInt() })
    .steps().joinToString(";") { "${hx(it.title)}/${hx(it.detail)}/${it.state.ordinal}" }

fun wire(f: List<String>): String {
    val m = list(f[1]).associate { it.split(':').let { (k, kind, v) -> text(k) to (if (kind == "s") text(v) else 5 as Any) } }
    return JoinProgress.parse(m).toSortedMap().entries.joinToString(",") { "${it.key}:${hx(it.value)}" }
}

fun roster(f: List<String>): String {
    val r = list(f[1]).associate { it.split(':').let { (i, p) -> i.toInt() to pin(p) } }
    val id = f[2].toInt(); val p = pin(f[3])
    val entry = try { Repin.entry(r, id, p); "ok" } catch (e: Repin.Refused) {
        when { "vault" in e.message!! -> "vault"; "malformed" in e.message!! -> "malformed"; else -> "key" }
    }
    val own = r[id]?.let { IdentityCheck.compare(p, mapOf(id to it)).name.replace("_", "") } ?: "OK"
    return "$entry ${Repin.changed(r, id, p)} ${Repin.afterUnlock(r, 9, id, p, null) != null} ${own.lowercase()} ${IdentityCheck.compare(p, r).name.replace("_", "").lowercase()}"
}

fun fields(f: String) = list(f).associate { it.split(':').let { (k, v) -> text(k) to text(v) } }
fun shown(e: Entry) = e.item!!.let { i ->
    hx(i.title) + "/" + hx(i.folder) + "/" + i.fields.toSortedMap().entries.joinToString(",") { hx(it.key) + ":" + hx(it.value) }
}

fun item(f: List<String>): String {
    val (kind, title, folder, notes, number) = f.subList(1, 6).map(::text)
    val old = Entry("a", "", "", "", "", false, 1uL, 1uL, false, item = Item(kind, text(f[8]), fields(f[7]), folder))
    val made = Items.newEntry(kind, title, fields(f[6]), notes, 5uL, folder)
    val edited = Items.edited(old, title, fields(f[6]), notes, 5uL)
    return listOf(shown(made), shown(edited), hx(Items.title(made.item!!)), hx(Items.title(old.item!!)), hx(Items.lastFour(number)),
        Items.canSave(title, fields(f[6]), notes)).joinToString(" ")
}

fun card(f: List<String>): String = CardScan.read(list(f[1]).map(::text)).let { c ->
    listOf(c.cardholder, c.number, c.expiry).joinToString(" ") { it?.let(::hx) ?: "-" }
}

fun codes(f: List<String>): String {
    val entries = list(f[2]).map { e ->
        val (id, host, user, issuer, account, secret, deleted) = e.split(':').let { it + "" }
        Entry(id, text(host), text(user), "p", "", false, 1uL, 1uL, deleted == "1",
            totp = if (secret == "") null else Totp(text(secret), text(issuer), text(account), 6u, 30u, TotpAlgorithm.SHA1))
    }
    var g = CodeImport.Gathered()
    val scans = list(f[1]).joinToString("") { s -> CodeImport.scan(g, text(s)).let { if (it == null) "x" else { g = it; "o" } } }
    val a = CodeImport.resolve(entries, g.codes, list(f[3]).associate { it.split(':').let { (i, id) -> i.toInt() to id } })
    return scans + " " + g.codes.joinToString(",") { hx(it.issuer) + ":" + hx(it.account) + ":" + hx(it.secret) } + " " +
        a.newLogins.joinToString(",") { hx(it.host) + ":" + hx(it.username) + ":" + it.quick + ":" + hx(it.totp!!.secret) + ":" + hx(it.loginUrl ?: "") } + " " +
        a.attach.joinToString(",") { (e, t) -> e.id + ":" + hx(t.secret) }
}
private operator fun <T> List<T>.component6() = this[5]
private operator fun <T> List<T>.component7() = this[6]

fun answer(line: String): String {
    val f = line.split('\t')
    return when (f[0]) {
        "T" -> limit(f); "J" -> steps(f); "N" -> wire(f); "R" -> roster(f); "I" -> item(f); "S" -> card(f); "K" -> codes(f)
        else -> error("no such rule")
    }
}

fun main(args: Array<String>) {
    if (args[0] == "run") {
        File(args[2]).bufferedWriter().use { out -> File(args[1]).forEachLine { out.write(answer(it)); out.write("\n") } }
        return
    }
    // bench CASES: each rule's own calls over the first 2,000 cases, ns a case, median of 9.
    for ((rule, lines) in File(args[1]).readLines().groupBy { it[0] }) {
        val cases = lines.take(2000)
        repeat(20) { cases.forEach { answer(it) } }
        val runs = List(9) { val t = System.nanoTime(); cases.forEach { answer(it) }; (System.nanoTime() - t) / cases.size }.sorted()
        println("$rule ${runs[4]}")
    }
    // One call each, as a row or a key press makes it.
    val card = Item("card", "", mapOf("cardholder" to "A Smith", "number" to "4111 1111 1111 1111", "expiry" to "08/29", "cvv" to "123"), "")
    val calls = listOf<Pair<String, () -> Any>>("title" to { Items.title(card) }, "own-title" to { Items.title(card.copy(title = "Visa")) },
        "lastFour" to { Items.lastFour("4111 1111 1111 1111") }, "canSave" to { Items.canSave("", card.fields, "") },
        "clean" to { JoinProgress.clean(" Mac ")!! })
    for ((name, call) in calls) {
        repeat(100_000) { call() }
        val runs = List(9) { val t = System.nanoTime(); repeat(20_000) { call() }; (System.nanoTime() - t) / 20_000 }.sorted()
        println("$name ${runs[4]}")
    }
}
