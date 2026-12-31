// serve <version> <folder>: a released version as a person has it, driven line by line from stdin (move.py), beside the Blood APP. Devices go by a letter; a file is
// a name in the folder. Each line is answered by one that begins with "= ".
import java.io.File
import java.util.Base64

fun serve(dir: File, n: String, at: File) {
    val v = versions(dir, listOf(n)).getValue(n); val net = Net()
    File(at, "region.json").takeIf { it.exists() }?.let { v.call("relay", it.readText()) }
    val devs = HashMap<String, Any>(); val waits = HashMap<String, Any?>(); val keys = HashMap<String, Any?>()
    var shipped = false; var pair: Side? = null
    fun hidden(o: Any, f: String) = o.javaClass.getDeclaredField(f).apply { isAccessible = true }
    // Driver.kt has the devices look for each other every 5 s; `shipped`, silent.py's: once a minute, as the app that people have.
    fun dev(a: String) = devs.getOrPut(a) { v.call("deviceReal", "Released $a", net, true)!!.also { d -> if (shipped) hidden(d, "config").get(d).let { hidden(it, "autoDialMs").setLong(it, 60_000) }; v.call("startAuto", d) } }
    fun out(name: String, t: String) { File(at, "$name.part").writeText(t); File(at, "$name.part").renameTo(File(at, name)) }
    fun shown(d: Any, to: String) = out(to, v.text("dump", v.call("session", d)!!).entries.joinToString("\n") { (k, y) -> k + "\t" + Base64.getEncoder().encodeToString(y.toByteArray()) })
    fun said(o: Map<String, Any?>) = "${o["kind"]} ${o["text"]}"
    while (true) {
        val a = (readLine() ?: return).split("\t")
        val r = try { when (a[0]) {
            // A vault on one device with everything in it: <device> <name> <seed>; code.txt, picture.png.
            "solo" -> { val d = dev(a[1]); val m = v.map("solo", d, a[2], PASS, true); out("code.txt", m["code"] as String); File(at, "picture.png").writeBytes(m["png"] as ByteArray)
                keys[a[1]] = v.call("key", m["code"], PASS); v.call("fill", d, a[3].toLong(), 25); "made" }
            "shown" -> { shown(dev(a[1]), a[2]); "shown" }
            "backup" -> { File(at, a[2]).writeBytes(v.call("backup", v.call("session", dev(a[1])), true) as ByteArray); "saved" }
            // <device> <backup> <code picture> <passphrase> <key picture> <name>
            "restore" -> { v.call("restoreNew", dev(a[1]), File(at, a[2]).readBytes(), v.call("key", read(File(at, a[3])), a[4]), v.call("keyOfPicture", File(at, a[5]).readBytes()), a[6], "another passphrase 7"); "restored" }
            // On a device with no vault: <device> <backup> <name> <key> <key>, each `picture.png` or `code.png:<passphrase>`; what the released app says where it refuses.
            "restoreWith" -> { val k = a.subList(4, 6).map { it.split(":", limit = 2).let { p -> if (p.size == 1) v.call("keyOfPicture", File(at, p[0]).readBytes()) else v.call("key", read(File(at, p[0])), p[1]) } }
                try { v.call("restoreNew", dev(a[1]), File(at, a[2]).readBytes(), k[0], k[1], a[3], "another passphrase 7"); "restored" } catch (e: Throwable) { "it says: " + v.call("describe", e) } }
            // Into the vault that is open: <device> <backup>.
            "into" -> try { v.call("restore", v.call("session", dev(a[1])), File(at, a[2]).readBytes()); "restored" } catch (e: Throwable) { "it says: " + v.call("describe", e) }
            // The code to scan goes into <file>.txt, and `end` waits for how it went. <device> <name> <file>
            "addkey" -> { val d = dev(a[1]); v.call("lock", d); val s = v.map("openWithShare", d, keys[a[1]], a[2]); waits[a[1]] = v.call("hostAddWithKey", d, a[2], s["share"]); out(a[3], (1..10).firstNotNullOf { v.call("code", d, "add") as String? }); "shows the code" }
            "host" -> { val d = dev(a[1]); v.call("lock", d); waits[a[1]] = v.call("hostUnlock", d, a[2]); out(a[3], (1..10).firstNotNullOf { v.call("code", d, "unlock") as String? }); "shows the code" }
            "scan" -> { val d = dev(a[1]); waits[a[1]] = v.call("scan", d, read(File(at, a[2]))); "scans" }
            "end" -> { val d = dev(a[1]); val o = v.map("outcome", waits.remove(a[1])); if (o["kind"] == "Unlocked") v.call("adopt", d, o); said(o) }
            "login" -> { v.call("addLogin", v.call("session", dev(a[1])), a[2], a[3], a[4]); "saved" }
            "has" -> { val s = v.call("session", dev(a[1]))!!; val end = System.currentTimeMillis() + a[3].toLong() * 1000; val t = System.currentTimeMillis()
                while (System.currentTimeMillis() < end && !(v.call("logins", s) as Map<*, *>).containsValue(a[2])) Thread.sleep(20)
                if ((v.call("logins", s) as Map<*, *>).containsValue(a[2])) "yes after ${System.currentTimeMillis() - t} ms" else "no" }
            // Until no file is missing here, <seconds> at most.
            "whole" -> { Thread.sleep(3_000); val s = v.call("session", dev(a[1]))!!; val t = System.currentTimeMillis(); val end = t + a[2].toLong() * 1000
                while (System.currentTimeMillis() < end && (v.call("missing", s) as List<*>).isNotEmpty()) Thread.sleep(50)
                (v.call("missing", s) as List<*>).size.let { if (it == 0) "whole after ${System.currentTimeMillis() - t} ms" else "$it files missing" } }
            // <device> <seed> <n>: that many logins more; how long a summary of this vault is.
            "many" -> { val x = v.call("session", dev(a[1]))!!; v.call("many", x, a[2].toLong(), a[3].toInt()); "summary ${(v.call("summary", x) as ByteArray).size}" }
            // One device with two vaults (Two.kt): <op> <home> ...; the vault that is open is the one of the last home named.
            "two" -> { val h = a.getOrNull(2)?.toInt(); val two = { pair!!.call("session", h) }; when (a[1]) {
                "new" -> { pair = v.side.javaClass.classLoader.loadClass("Two").getDeclaredConstructor().newInstance() as Side; pair!!.call("new", "Released two", v.call("net", net)); "one device, two homes" }
                "solo" -> { keys["two$h"] = v.call("key", pair!!.call("solo", h, a[3], PASS), PASS); "made" }
                "open" -> { pair!!.call("open", h, keys["two$h"], a[3]); "open" }
                "hostAdd", "hostUnlock" -> { waits["two"] = if (a[1] == "hostAdd") pair!!.call("hostAdd", h, keys["two$h"], a[3]) else pair!!.call("hostUnlock", h, a[3]); out(a[4], pair!!.call("code", h) as String); "shows the code" }
                "scan" -> { waits["two"] = pair!!.call("scan", h, read(File(at, a[3]))); "scans" }
                "end" -> { val o = v.map("outcome", waits.remove("two")); if (o["kind"] == "Unlocked") pair!!.call("adopt", h, o); if (o["kind"] == "AddedDevice") keys["two$h"] = v.call("key", pair!!.call("newKey", h, o, PASS, "two"), PASS); said(o) }
                "login" -> { v.call("addLogin", two(), a[3], a[4], a[5]); "saved" }
                // <home> <seconds> <password>: until it is there. `all`: every password there is, sorted.
                "has" -> { val t = System.currentTimeMillis(); val end = t + a[3].toLong() * 1000; val there = { (v.call("logins", two()) as Map<*, *>).containsValue(a[4]) }; while (System.currentTimeMillis() < end && !there()) Thread.sleep(20)
                    if (there()) "yes after ${System.currentTimeMillis() - t} ms" else "no" }
                "all" -> (v.call("logins", two()) as Map<*, *>).values.map { "$it" }.sorted().joinToString(",")
                "lock" -> { pair!!.call("lock", h); "locked" }
                else -> "what is two ${a[1]}?" } }
            "shipped" -> { shipped = true; "as shipped" }
            // Sharing with another person (share.py). The owner's vault is open: its code goes into <file>.txt. <device> <file>
            "share" -> { val d = dev(a[1]); waits[a[1]] = v.call("hostShare", d); out(a[2], v.call("code", d, "unlock") as String); "shows the code" }
            "sharescan" -> { val d = dev(a[1]); waits[a[1]] = v.call("shareScan", d, read(File(at, a[2]))); "scans" }
            // The owner is asked once: <device> <yes|no>; who asks.
            "answer" -> { val d = dev(a[1]); val who = v.call("asked", d); v.call("answerShare", d, a[2] == "yes"); "asked: $who" }
            "sharelogins" -> { v.call("shareLogins", v.call("session", dev(a[1])), true); "shared" }
            // What the owner shares, what the other person has: <device> <file>, a login a line, its fields in base64.
            "shares", "given" -> { val l = v.call(a[0], if (a[0] == "given") dev(a[1]) else v.call("session", dev(a[1]))) as List<*>; out(a[2], l.joinToString("\n") { Base64.getEncoder().encodeToString("$it".toByteArray()) }); "${l.size} logins" }
            "savelocked" -> { v.call("saveLocked", dev(a[1]), a[2], a[3], a[4]); "saved" }
            "delete" -> { v.call("deleteLogin", v.call("session", dev(a[1])), a[2]); "deleted" }
            "repassword" -> { v.call("editPassword", v.call("session", dev(a[1])), a[2], a[3]); "changed" }
            "ofsite" -> (v.call("ofSite", v.call("session", dev(a[1])), a[2]) as List<*>).joinToString(" ; ")
            "ismember" -> "${v.call("isMember", dev(a[1]))}"
            "removemembers" -> { v.call("removeMembers", v.call("session", dev(a[1]))); "removed" }
            "linked" -> if (v.call("linked", dev(a[1])) == true) "linked" else "not linked"
            "size" -> "summary ${(v.call("summary", v.call("session", dev(a[1]))) as ByteArray).size}"
            "lock" -> { v.call("lock", dev(a[1])); "locked" }
            else -> "what is ${a[0]}?"
        } } catch (e: Throwable) { "FAILED $e at ${e.stackTrace.filter { it.className.startsWith("Driver") || it.className.startsWith("com.vulti") }.take(4)}" }
        println("= $r"); System.out.flush()
    }
}
