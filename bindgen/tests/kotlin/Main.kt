// The twin of tests/swift/main.swift. `MainKt <cases.tsv>` or `MainKt bench`;
// -Dvb.test.native=jni runs it over the JNI backing.
package com.vulti.blood

import kotlin.concurrent.thread
import kotlin.system.exitProcess

var failures = 0
var checks = 0

fun expect(ok: Boolean, what: () -> String) {
    checks++
    if (!ok && ++failures <= 20) println("FAIL ${what()}")
}

inline fun <reified E : Exception> expectError(what: String, body: () -> Unit) {
    try {
        body()
        expect(false) { "$what: no error" }
    } catch (e: Exception) {
        expect(e is E) { "$what: $e" }
    }
}

fun hex(s: String) = ByteArray(s.length / 2) { s.substring(it * 2, it * 2 + 2).toInt(16).toByte() }
fun hex(b: ByteArray) = b.joinToString("") { "%02x".format(it) }

/** An input the typed wrapper cannot say (not UTF-8, a broken frame). */
class NotExpressible : Exception()

internal fun <T> parse(b: ByteArray, read: (VbReader) -> T): T {
    val d = java.nio.ByteBuffer.allocateDirect(b.size).order(java.nio.ByteOrder.LITTLE_ENDIAN)
    d.put(b)
    d.clear()
    try {
        val r = VbReader(d, b.size)
        return read(r).also { r.finish() }
    } catch (e: VbMalformed) {
        throw NotExpressible()
    }
}

fun text(s: String) = parse(hex(s)) { it.restString() }
fun textOrNull(s: String) = if (s.isEmpty()) null else text(s)
internal fun frame(write: (VbFrame) -> Unit) = VbFrame().also(write).toByteArray()
fun direct(b: ByteArray): java.nio.ByteBuffer = java.nio.ByteBuffer.allocateDirect(b.size).put(b).also { it.clear() }

fun style(a: List<String>): VbGenpass.PasswordStyle {
    val (w, d, s) = a.take(3).map { it.toULong() }
    if (w > 255u || d > 1u || s > 1u) throw NotExpressible()
    return VbGenpass.PasswordStyle(w.toUByte(), d == 1uL, s == 1uL)
}

/** The case through the typed wrapper, and its answer framed again. */
fun answer(symbol: String, a: List<String>): ByteArray? {
    fun opt(s: String?) = frame { w -> w.bool(s != null); if (s != null) w.restString(s) }
    fun codes(c: () -> VbCodeImport.ImportedCodes): ByteArray = try {
        val r = c()
        frame { it.u8(0u); r.write(it) }
    } catch (e: VbCodeImport.CodeImportException) {
        byteArrayOf(when (e) {
            is VbCodeImport.CodeImportException.NotCodeExport -> 1
            is VbCodeImport.CodeImportException.EncryptedCodeExport -> 2
            is VbCodeImport.CodeImportException.FileTooLarge -> 3
        })
    }
    fun records(s: String) = parse(hex(s)) { r -> r.list { VbUsage.UsageRecord.read(r) } }
    return when (symbol) {
        "vb_genpass_generate_password" -> VbGenpass.generatePassword(style(a), hex(a[3])).let { r -> frame { r.write(it) } }
        "vb_genpass_password_bits" -> VbGenpass.passwordBits(style(a)).let { r -> frame { it.u32(r) } }
        "vb_genpass_crack_times" -> VbGenpass.crackTimes(style(a)).let { r -> frame { r.write(it) } }
        "vb_genpass_human_duration" -> VbGenpass.humanDuration(Double.fromBits(a[0].toULong().toLong())).toByteArray()
        "vb_genpass_strength_line" -> VbGenpass.strengthLine(style(a)).toByteArray()
        "vb_usage_add" -> {
            val own = parse(hex(a[1])) { r -> r.list { VbUsage.Use.read(r) } }
            VbUsage.add(textOrNull(a[0]), own, a[2].toULong())?.toByteArray()
        }
        "vb_usage_entry" -> VbUsage.entry(records(a[0]), text(a[1]), a[2].toULong()).let { r -> frame { r.write(it) } }
        "vb_usage_summary" -> VbUsage.summary(records(a[0]), a[1].toULong()).let { r -> frame { r.write(it) } }
        "vb_login_page_normalize" -> opt(VbLoginPage.normalize(text(a[0]), text(a[1])))
        "vb_login_page_open" -> opt(VbLoginPage.open(text(a[0]), textOrNull(a[1])))
        "vb_login_page_of_proposal" ->
            opt(VbLoginPage.ofProposal(text(a[0]), text(a[1]), textOrNull(a[2]), textOrNull(a[3])))
        "vb_code_import_migration" -> text(a[0]).let { codes { VbCodeImport.migration(it) } }
        "vb_code_import_export" -> codes { VbCodeImport.export(hex(a[0])) }
        "vb_code_import_plan" -> {
            val roots = parse(hex(a[1])) { VbCodeImport.Roots.read(it) }
            val totps = parse(hex(a[2])) { r -> r.list { VbCodeImport.Totp.read(r) } }
            VbCodeImport.plan(text(a[0]), roots, totps).let { r -> frame { w -> w.list(r) { it.write(w) } } }
        }
        else -> error("no such symbol: $symbol")
    }
}

fun vectors(path: String) {
    val count = sortedMapOf<String, IntArray>()
    java.io.File(path).forEachLine { line ->
        val f = line.split("\t")
        val want = if (f.last() == "-") null else hex(f.last())
        val c = count.getOrPut(f[0]) { IntArray(3) }
        try {
            val got = try { answer(f[0], f.subList(1, f.size - 1)) } catch (e: VbNoResult) { null }
            c[0]++
            if (want == null) c[1]++
            expect(got contentEquals want) { "${line.take(300)}: ${got?.let(::hex)}" }
        } catch (e: NotExpressible) {
            c[2]++
        } catch (e: Exception) {
            expect(false) { "${line.take(300)}: $e" }
        }
    }
    for ((k, c) in count) println("  $k: ${c[0]} cases, ${c[1]} with no result, ${c[2]} not expressible in types")
}

fun byHand() {
    val random = hex("92e08fffe5742b0030b2335be9a985473841662c484cded14aefa5d147e52664")
    val style = VbGenpass.PasswordStyle(4u, digits = false, special = true)
    val all = VbGenpass.PasswordStyle(4u, digits = true, special = true)
    expect(VbGenpass.generatePassword(style, random) == VbGenpass.GeneratedPassword(20u, "BannerOriginalEcologyDiamond!")) { "generatePassword" }
    expect(VbGenpass.passwordBits(all) == 56u) { "passwordBits" }
    expect(VbGenpass.strengthLine(all) == "Takes about 22,000 years to guess.") { "strengthLine" }
    expect(VbGenpass.humanDuration(2.6) == "3 seconds") { "humanDuration" }
    expectError<VbNoResult>("random ran out") { VbGenpass.generatePassword(style, byteArrayOf(1, 2, 3)) }

    val fresh = List(2) { VbGenpass.generatePasswordSystem(VbGenpass.PasswordStyle(5u, digits = true, special = true)) }
    expect(fresh[0] != fresh[1] && fresh.all { p -> p.length > 15 && p.all { it in '!'..'~' } }) { "generatePasswordSystem" }

    val id = "9e37b79b94f7a14c"
    val now = 1_798_113_600uL
    val notes = VbUsage.add(null, listOf(VbUsage.Use(1_798_113_540u, id)), now)
    expect(notes == """{"since":20811,"u":{"9e37b79b94f7a14c":[1798113540,20811,1]},"v":1}""") { "add: $notes" }
    expect(VbUsage.add(notes, emptyList(), now) == null) { "add: nothing new is null" }
    val records = listOf(VbUsage.UsageRecord(7u, notes!!), VbUsage.UsageRecord(9u, "not a record"))
    val e = VbUsage.entry(records, id, now)
    expect(e == VbUsage.EntryUsage(1u, 1u, 1_798_113_540u, List(11) { 0u } + 1u, listOf(VbUsage.DeviceUses(7u, 1u)))) { "entry: $e" }
    val s = VbUsage.summary(records, now)
    expect(s.entries == listOf(VbUsage.RecentUses(id, 1u, 1_798_113_540u)) && s.since != null) { "summary: $s" }
    expect(VbUsage.summary(emptyList(), 0u) == VbUsage.UsageSummary(null, emptyList())) { "summary of nothing" }

    expect(VbLoginPage.normalize("https://jo@example.com/login?u=jo", "example.com") == "https://example.com/login") { "normalize" }
    expect(VbLoginPage.normalize("https://example.com/", "example.com") == null) { "normalize: none" }
    expect(VbLoginPage.open("example.co.uk", null) == "https://example.co.uk/") { "open" }

    val c = VbCodeImport.migration("otpauth-migration://offline?data=CgkKBWhlbGxvIAE=")
    fun totp(secret: String, issuer: String, account: String, a: VbCodeImport.TotpAlgorithm) =
        VbCodeImport.Totp(secret, issuer, account, 6u, 30u, a, 0u, alone = false, fixed = false)
    expect(c == VbCodeImport.ImportedCodes(0u, 1u, 0u, 0u, listOf(totp("NBSWY3DP", "", "", VbCodeImport.TotpAlgorithm.SHA1)), emptyList())) { "migration: $c" }
    expectError<VbCodeImport.CodeImportException.NotCodeExport>("export of junk") { VbCodeImport.export("junk".toByteArray()) }
    expect(
        VbCodeImport.plan("[]", VbCodeImport.Roots(emptyList(), listOf("github.com")),
            listOf(totp("A", "github.com", "jo", VbCodeImport.TotpAlgorithm.SHA256)))
            == listOf(VbCodeImport.CodePlacement.NewLogin("github.com")),
    ) { "plan" }
    expectError<CharacterCodingException>("a lone surrogate") { VbLoginPage.open("\uD800", null) }
    println("  by hand: done")
}

fun bigRecords(): List<VbUsage.UsageRecord> {
    val u = (0 until 5000).joinToString(",") { "\"%016x\":[1798113540,20811,${it % 9 + 1}]".format(it) }
    return listOf(VbUsage.UsageRecord(1u, """{"v":1,"since":20811,"u":{$u}}"""))
}

fun grows() {
    val s = VbUsage.summary(bigRecords(), 1_798_113_600u)
    val right = s.entries.withIndex().all { (i, e) ->
        e == VbUsage.RecentUses("%016x".format(i), (i % 9 + 1).toUInt(), 1_798_113_540u)
    }
    expect(s.entries.size == 5000 && right) { "big summary" }
    val bytes = frame { s.write(it) }.size
    expect(bytes > VbLibrary.FIRST_CAPACITY) { "big summary: only $bytes bytes" }
    println("  a result of $bytes bytes past a buffer of ${VbLibrary.FIRST_CAPACITY}: right")
}

/** The library's words about a trap can have a secret in them: nothing that prints the exception shows them. */
fun trapWords() {
    val secret = "MARKED-SECRET-7c1f"
    val t = VbTrap("f", 3, "index 9 of $secret")
    val outer = RuntimeException("outside", t)
    for (said in listOf(t.message, t.localizedMessage, "$t", t.stackTraceToString(), outer.stackTraceToString(), RuntimeException(t).message, "${Result.failure<Int>(t)}")) {
        expect(said != null && secret !in said) { "a trap's words are shown" }
    }
    expect(t.message == "f: trap 3") { "a trap's message" }
}

fun traps() {
    val blood = VbUsage.library.native.reportsTraps
    fun call(what: String, body: (VbUsageNative, java.nio.ByteBuffer, Long) -> Int) {
        try {
            val r = VbUsage.library.call("vb_usage_summary", { n, o, c -> body(n, o, c) }) { it.restBytes() }
            expect(!blood && r == null) { "$what: an answer, not a trap" }
            println("  $what: no result (a library without traps)")
        } catch (e: VbTrap) {
            expect(e.code != 0 && blood) { "$what: $e" }
            println("  $what: ${e.message}")
        }
    }
    if (blood) call("`out` overlapping an input") { n, out, cap -> n.vb_usage_summary(out, 4, 0, out, cap) }
    call("null pointer with a length") { n, out, cap -> n.vb_usage_summary(null, 5, 0, out, cap) }
    expect(VbUsage.summary(emptyList(), 0u).entries.isEmpty()) { "after a trap" }
    expect(VbGenpass.passwordBits(VbGenpass.PasswordStyle(4u, true, true)) == 56u) { "after a trap elsewhere" }
}

fun wiped() {
    VbGenpass.strengthLine(VbGenpass.PasswordStyle(4u, digits = true, special = true))
    val left = VbUsage.library.call("vb_usage_summary", { n, out, cap ->
        if ((0 until 34).any { out.get(it) != 0.toByte() }) -3 else n.vb_usage_summary(direct(ByteArray(4)), 4, 0, out, cap)
    }) { it.restBytes() }
    expect(left != null) { "the last result is still in the buffer" }
    VbLoginPage.open("wiped.example", null)
    val f = VbThread.current.input(0)
    val clean = (0 until f.buffer.capacity()).all { f.buffer.get(it) == 0.toByte() }
    expect(clean && f.size == 0) { "the last input is still in the thread's frame" }
    expect(VbThread.current.input(0) !== f) { "a frame in use was given out again" }
    f.wipe()
    expect(VbThread.current.input(0) === f) { "a frame given back is used again" }
    f.string("a".repeat(5000) + "é😀")
    val all = f.toByteArray()
    f.wipe()
    expect(all contentEquals frame { w -> w.bytes(("a".repeat(5000) + "é😀").toByteArray()) }) { "a frame that grew" }
}

/** Every type and way of passing, over a C library that gives back its input. */
fun echo() {
    val numbers = VbEcho.Numbers(255u, 0xDEADBEEFu, ULong.MAX_VALUE, true, -1.5f, Double.POSITIVE_INFINITY)
    val data = byteArrayOf(0, -1)
    val all = VbEcho.Everything(
        numbers, "ż\u0000\uFEFF😀", data, listOf(emptyList(), listOf(null, "", "x")),
        VbEcho.Shape.In("c", VbEcho.Color.DEFAULT),
        listOf(VbEcho.Shape.Point, VbEcho.Shape.Many(listOf(VbEcho.Color.RED, VbEcho.Color.DEFAULT))), 7u, null,
    )
    val back = VbEcho.frame(all)
    // A data class compares an array by identity.
    expect(back.data contentEquals data && back.copy(data = data) == all) { "echo: $back" }
    val words = listOf(255uL, 0xDEADBEEFuL, ULong.MAX_VALUE, 1uL, (-1.5f).toRawBits().toUInt().toULong(),
        Double.POSITIVE_INFINITY.toRawBits().toULong())
    val framed = frame { w -> words.forEach { w.u64(it) } }
    expect(VbEcho.numbers(numbers) contentEquals framed) { "echo: a record as scalars" }
    expect(VbEcho.scalars(255u, 0xDEADBEEFu, ULong.MAX_VALUE, true, -1.5f, Double.POSITIVE_INFINITY) contentEquals framed) { "echo: scalars" }
    expect(VbEcho.nothing() == 42u) { "echo: no arguments" }
    val flags = VbEcho.Flags(true, 7u, false, "hi", null)
    val bits = byteArrayOf(65, 7, 0, 0, 0, 2, 0, 0, 0, 104, 105)
    expect(VbEcho.flagged(flags) contentEquals bits) { "echo: flags written" }
    expect(VbEcho.flags(byteArrayOf(1) + bits) == flags) { "echo: flags read, after the byte every result starts with" }
    expect(VbEcho.flags(byteArrayOf(1, -126, 0, 0, 0, 0, -56)) == VbEcho.Flags(false, 0u, true, null, VbEcho.Color.DEFAULT)) { "echo: flags" }
    for (bad in listOf(byteArrayOf(0, 0, 0, 0, 0, 0), byteArrayOf(1, 4, 0, 0, 0, 0), byteArrayOf(1, 0, 0, 0, 0))) {
        expectError<VbMalformedResult>("echo: flags ${bad.toList()}") { VbEcho.flags(bad) }
    }
    fun reply(vararg b: Int, more: ByteArray? = null) = VbEcho.reply(ByteArray(b.size) { b[it].toByte() }, more)
    expect(reply(1, 1, 9, 1, 0, 0, 0, 3) == VbEcho.Shape.Many(listOf(VbEcho.Color.RED))) { "echo: ok tag" }
    expect(reply(1, 0) == null) { "echo: none by its tag" }
    expect(reply() == null) { "echo: none by VB_NONE" }
    expect(reply(1, 0, more = byteArrayOf(1, 1, 0)) == VbEcho.Shape.Point) { "echo: optional bytes" }
    try {
        reply(0, 1, 2, 0, 0, 110, 111)
        expect(false) { "echo: no error" }
    } catch (e: VbEcho.EchoException.Refused) {
        expect(e.code == 513u && e.why == "no") { "echo: an error with a payload" }
    }
    for (bad in listOf(intArrayOf(1, 2), intArrayOf(1, 0, 0), intArrayOf(1, 1, 8), intArrayOf(1, 1, 9, 1, 0, 0, 0, 4),
        intArrayOf(5), intArrayOf(2, 0), intArrayOf(1, 1, 9, 255, 255, 255, 255))) {
        expectError<VbMalformedResult>("echo: ${bad.toList()}") { reply(*bad) }
    }
    println("  every schema type, there and back: right")
}

fun malformed() {
    expectError<VbMalformedResult>("a wrong shape") {
        VbUsage.library.call("vb_usage_summary", { n, o, c -> n.vb_usage_summary(direct(ByteArray(4)), 4, 0, o, c) }) { it.u32() }
    }
    expectError<NotExpressible>("a wrong count") { parse(ByteArray(4) { -1 }) { r -> r.list { r.u8() } } }
    expectError<NotExpressible>("not UTF-8") { parse(byteArrayOf(0xC3.toByte(), 0x28)) { it.restString() } }
}

fun threads() {
    val wrong = java.util.concurrent.atomic.AtomicInteger()
    (0 until 200).map { i ->
        thread {
            val ok = try {
                (0 until 20).all {
                    VbLoginPage.open("h$i.example", null) == "https://h$i.example/" &&
                        VbUsage.summary(emptyList(), 0u).entries.isEmpty()
                }
            } catch (e: Throwable) {
                false
            }
            if (!ok) wrong.incrementAndGet()
        }
    }.forEach { it.join() }
    expect(wrong.get() == 0) { "threads: $wrong of 200 wrong" }
    println("  200 threads over two libraries: right")
}

@Volatile var sink = 0

/** The two by turns, in runs of about 2 ms, after the JIT. */
fun pair(a: () -> Int, b: () -> Int): Pair<List<Double>, List<Double>> {
    fun run(n: Int, f: () -> Int): Double {
        var x = 0
        val t = System.nanoTime()
        repeat(n) { x += f() }
        sink = x
        return (System.nanoTime() - t).toDouble() / n
    }
    val end = System.nanoTime() + 1_000_000_000
    while (System.nanoTime() < end) { run(20, a); run(20, b) }
    val n = maxOf(1, (2e6 / List(5) { run(20, a) }.min()).toInt())
    val x = ArrayList<Double>()
    val y = ArrayList<Double>()
    repeat(101) { x += run(n, a); y += run(n, b) }
    return x.sorted() to y.sorted()
}

fun bench() {
    fun line(name: String, direct: () -> Int, wrapper: () -> Int) {
        val (c, w) = pair(direct, wrapper)
        println(
            "  %-28s bare call %7.0f (%.0f)  wrapper %7.0f (%.0f)  added %6.0f (%.0f)"
                .format(name, c[50], c[0], w[50], w[0], w[50] - c[50], w[0] - c[0]),
        )
    }
    println("ns per call, median of 101 (fastest); the bare call is the backing alone, buffers ready made")
    val out = java.nio.ByteBuffer.allocateDirect(1 shl 20)
    val cap = (1 shl 16).toLong()
    val style = VbGenpass.PasswordStyle(4u, digits = true, special = true)
    val none = VbEcho.library.native
    line("a C function of no work", { none.vb_echo_no_args(out, cap) }, { VbEcho.nothing().toInt() })
    val genpass = VbGenpass.library.native
    line("genpass.password_bits", { genpass.vb_genpass_password_bits(4, 1, 1, out, cap) }, { VbGenpass.passwordBits(style).toInt() })
    val host = "accounts.example.co.uk"
    val url = "https://accounts.example.co.uk/login"
    val hostB = direct(host.toByteArray())
    val urlB = direct(url.toByteArray())
    val login = VbLoginPage.library.native
    line("login_page.open",
        { login.vb_login_page_open(hostB, hostB.capacity().toLong(), urlB, urlB.capacity().toLong(), out, cap) },
        { VbLoginPage.open(host, url)!!.length })
    val id = "9e37b79b94f7a14c"
    val small = (1..3).map { d -> VbUsage.UsageRecord(d.toUByte(), """{"v":1,"since":20711,"u":{"$id":[1798113540,20811,$d,20790,2]}}""") }
    val usage = VbUsage.library.native
    fun summary(name: String, rs: List<VbUsage.UsageRecord>, cap: Long) {
        val f = direct(frame { w -> w.list(rs) { it.write(w) } })
        line(name,
            { usage.vb_usage_summary(f, f.capacity().toLong(), 1_798_113_600, out, cap) },
            { VbUsage.summary(rs, 1_798_113_600u).entries.size })
    }
    summary("usage.summary, 3 records", small, cap)
    summary("usage.summary, 5,000 entries", bigRecords(), 1L shl 20)
}

fun main(args: Array<String>) {
    val jni = System.getProperty("vb.test.native") == "jni"
    if (jni) {
        VbGenpass.library.native = VbGenpassJni
        VbUsage.library.native = VbUsageJni
        VbLoginPage.library.native = VbLoginPageJni
        VbCodeImport.library.native = VbCodeImportJni
        VbEcho.library.native = VbEchoJni
    }
    val kind = if (VbUsage.library.native.reportsTraps) "Blood" else "Rust reference"
    println("Kotlin over ${if (jni) "JNI" else "JNA"}, $kind libraries")
    if (args[0] == "bench") return bench()
    vectors(args[0])
    byHand()
    grows()
    trapWords()
    traps()
    wiped()
    echo()
    malformed()
    threads()
    println("kotlin: $checks checks, $failures failed")
    exitProcess(if (failures == 0) 0 else 1)
}
