// serve <version> <folder>: a released version as a person has it, driven line by line from stdin (move.py), beside the Blood APP. Devices go by a letter; a file is
// a name in the folder. Each line is answered by one that begins with "= ".
import java.io.File
import java.util.Base64

fun serve(dir: File, n: String, at: File) {
    val v = versions(dir, listOf(n)).getValue(n); val net = Net()
    File(at, "region.json").takeIf { it.exists() }?.let { v.call("relay", it.readText()) }
    val devs = HashMap<String, Any>(); val waits = HashMap<String, Any?>(); val keys = HashMap<String, Any?>()
    fun dev(a: String) = devs.getOrPut(a) { v.call("deviceReal", "Released $a", net, true)!!.also { v.call("startAuto", it) } }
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
            "size" -> "summary ${(v.call("summary", v.call("session", dev(a[1]))) as ByteArray).size}"
            "lock" -> { v.call("lock", dev(a[1])); "locked" }
            else -> "what is ${a[0]}?"
        } } catch (e: Throwable) { "FAILED $e at ${e.stackTrace.filter { it.className.startsWith("Driver") || it.className.startsWith("com.vulti") }.take(4)}" }
        println("= $r"); System.out.flush()
    }
}
