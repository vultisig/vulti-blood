// One released device as a person has it, in a process of its own: its engine with the real mDNS (the desktop app's JmDNS) and tailcat, told line by line from stdin what to do
// (found.py). Every answer begins with "= "; what changes meanwhile is told as "NOW ... @ms". Test vaults alone.
import com.vulti.engine.*
import uniffi.vulti_ffi.*
import java.io.File
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

fun main(a: Array<String>) {
    val (name, at) = a; val dir = File(at)
    File(dir, "region.json").takeIf { it.exists() }?.let { f -> val o = Tailcat
        for ((n, v) in listOf("relay" to Json.parse(f.readText()), "relayAt" to System.currentTimeMillis())) o.javaClass.getDeclaredField(n).apply { isAccessible = true }.set(null, v) }
    // As shipped: every constant of the engine is its own (EngineConfig()).
    val d = Device(name, LocalNet(), config = EngineConfig(tailcat = System.getenv("NO_TAILCAT") == null)); val waits = HashMap<String, LinkedBlockingQueue<Outcome>>(); val say = { s: String -> synchronized(System.out) { println(s); System.out.flush() } }
    if (System.getenv("TRACE") != null) d.auto.log = { say("     $it @${System.currentTimeMillis()}") }
    fun put(f: String, t: String) { File(dir, "$f.part").writeText(t); File(dir, "$f.part").renameTo(File(dir, f)) }
    thread(isDaemon = true) { var was = ""; while (true) { Thread.sleep(20)
        val v = d.vault?.takeIf { !it.isLocked }; val m = d.vaults.membership()
        val now = "open=${v != null}" + Connections.now(d.vaults.home).map { " with=${it.name}:${it.way}" }.sorted().joinToString("") + (v?.let { " members=${it.sharedState().members.size} entries=${it.contents.entries.count { e -> !e.deleted }}" } ?: " kept=${d.vaults.mainRoster()?.members?.size ?: -1} carried=${d.vaults.unsyncedCount()}") +
            (m?.let { " ship=${it.version} book=${it.tcs.keys.sorted().joinToString("")} waiting=${d.memberUpdated} unsynced=${d.vaults.sharedSaves().size}" } ?: "") + " gone=${d.noLongerShared}"
        if (now != was) { was = now; say("NOW $now @${System.currentTimeMillis()}") } } }
    var key: EmergencyKey? = null
    while (true) {
        val x = (readLine() ?: return).split("\t")
        val r = try { when (x[0]) {
            "auto" -> { d.auto.start(); "on" }
            "off" -> { d.auto.stop(); d.vaults.tailcat()?.let { t -> t.javaClass.methods.firstOrNull { it.name == "stop" || it.name == "close" }?.invoke(t) }; "off" }
            "solo" -> { d.biometrics(); val s = OneDevice.prepare(d.vaults.locate(x[1]), ownIdentity(d.identity)); val code = s.qr("a passphrase 7", s.vaultName); d.vault = OneDevice.commit(d.vaults, s); d.auto.setUnlocked(d.vault); key = Emergency.open(code, "a passphrase 7"); put("${x[2]}", code); "made" }
            "setup" -> { d.setupQrs.clear(); waits["w"] = d.async { d.biometrics(); it.hostSetup(d.vaults.locate(x[1]), x[2].toInt()) }; put(x[3], d.setupQrs.poll(20, TimeUnit.SECONDS)!!.second); "shows" }
            "setup2" -> { put(x[1], d.setupQrs.poll(60, TimeUnit.SECONDS)!!.second); "shows" }
            "host" -> { d.auto.paused = true; d.qrs.clear(); waits["w"] = d.host(x[1]); put(x[2], d.qrs.poll(20, TimeUnit.SECONDS)!!); "shows" }
            "add" -> { d.addQrs.clear(); waits["w"] = d.addDevice(x[1]); put(x[2], d.addQrs.poll(20, TimeUnit.SECONDS)!!.second); "shows" }
            "add2" -> { put(x[1], d.addQrs.poll(90, TimeUnit.SECONDS)!!.second); "shows" }
            "scan" -> { d.auto.paused = true; waits["w"] = d.scan(x[1]); "scans" }
            "join" -> { d.auto.paused = true; waits["w"] = d.shareScan(x[1]); "scans" }
            "share" -> { d.auto.paused = true; d.qrs.clear(); d.asked.clear(); waits["w"] = d.hostShare(); put(x[1], d.qrs.poll(20, TimeUnit.SECONDS)!!); "shows" }
            "yes" -> { val who = d.asked.poll(60, TimeUnit.SECONDS); d.engine.answerShare(true); "asked $who" }
            "end" -> { val o = waits.remove("w")!!.poll(120, TimeUnit.SECONDS) ?: Outcome.Failed("nothing in 120 s"); val u = d.adopt(o); d.auto.paused = false; d.auto.refresh(); "${o.javaClass.simpleName} ${(o as? Outcome.Failed)?.reason ?: ""} $u" }
            "lock" -> { d.lock(); "locked" }
            "login" -> { d.vault!!.addAll(listOf(login(x[1], x[2], x[3]).copy(totp = if (x.size > 4) totpFromSecret("JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP", x[1], x[2]) else null))); "saved" }
            "many" -> { d.vault!!.addAll(List(x[1].toInt()) { login("site%04d.example".format(it), "ada", "Many-$it!word") }); "saved" }
            "mark" -> { val s = d.vault!!; s.setShared(s.contents.entries.first { it.host == x[1] && !it.deleted }, true); "shared" }
            "change" -> { val s = d.vault!!; val e = s.contents.entries.first { it.host == x[1] && !it.deleted }; s.edit(e, e.host, e.username, x[2], e.notes, e.quick, e.totp); "changed" }
            "code" -> { val s = d.vault!!; val e = s.contents.entries.first { it.host == x[1] && !it.deleted }; s.edit(e, e.host, e.username, e.password, e.notes, e.quick, totpFromSecret("JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP", x[1], "ada")); "a code" }
            "all" -> { d.vault!!.setShareAll(true); "shared" }
            "sharecodes" -> "always"
            "remove" -> { d.vault!!.sharedState().members.forEach { m -> d.vault!!.removeMember(m.id) }; "removed" }
            "save" -> { d.biometrics(); d.quick.saveLocked(x[1], x[2], x[3], null); d.auto.refresh(); "saved" }
            "get" -> { d.biometrics(); d.quick.find(x[1]).joinToString(",") { it.password }.ifEmpty { "nothing" } }
            "has" -> "${d.vault?.contents?.entries?.any { !it.deleted && it.host == x[1] && it.password == x[2] } == true}"
            "ask" -> "${d.auto.askCode(x[1], x[2])}"
            "asked" -> d.codeAsks.joinToString(",") { it.id }.ifEmpty { "none" }
            "give" -> d.codeAsks.last().let { q -> "${d.auto.giveCodeOf(q.id, d.vault!!.contents.entries.first { it.host == x[1] }.totp!!) != null}" }
            "answer" -> "${d.auto.myAsk(x[1])?.state}"
            "loginasks" -> d.auto.loginAsks().joinToString(",") { it.id }.ifEmpty { "none" }
            "allow" -> d.auto.loginAsks().last().let { q -> "${d.auto.allowLogins(q.id, q.logins.map { it.id }, 15) != null}" }
            "decline" -> d.auto.loginAsks().last().let { q -> "${d.auto.declineLoginAsk(q.id)}" }
            "waits" -> "${d.vault!!.contents.pending.any { it.host == x[1] && it.password == x[2] }}"
            "update" -> { val s = d.vault!!; val p = s.contents.pending.first { it.host == x[1] && it.password == x[2] }; s.resolve(p, uniffi.vulti_ffi.SaveResolution.Update(s.contents.entries.first { it.host == x[1] && !it.deleted }.id)); "updated" }
            "where" -> "${d.vaults.tailcat()?.address(waitMs = 20_000)?.length ?: 0}"
            "quit" -> { d.auto.stop(); say("= bye"); kotlin.system.exitProcess(0) }
            else -> "what is ${x[0]}?"
        } } catch (e: Throwable) { "FAILED $e at ${e.stackTrace.take(5)}" }
        say("= $r @${System.currentTimeMillis()}")
    }
}
