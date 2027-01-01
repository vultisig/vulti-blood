// folders <out> <versions> <seed> <logins>: test vaults on disk as each released version leaves them, for the Blood APP (app.sh).
//   <out>/<version>/flat     what 26.6 has: everything at the root
//   <out>/<version>/homes    what 26.7 and later have after their first start: homes/0, homes/moved (Homes.kt, Homes.swift)
//   <out>/<version>/two      two vaults: homes/0 and homes/1
// The names are Apple's (the ones the Blood app reads); the slots, the logs and the files are bytes the released code wrote.
//   <out>/<version>/vault0, vault1   the code, the name, what the vault shows, and all the device keeps of it
import java.io.File
import java.math.BigInteger
import java.security.KeyPair
import java.security.interfaces.ECPrivateKey
import java.util.Base64

private fun scalar(k: Any?): ByteArray = ((k as KeyPair).private as ECPrivateKey).s.let { s: BigInteger -> val b = s.toByteArray(); ByteArray(32).also { o -> val n = minOf(32, b.size); b.copyInto(o, 32 - n, b.size - n, b.size) } }

/** The files of one vault under [to]: `own` names, and `main/` for what lies in the app group (app.places). */
@Suppress("UNCHECKED_CAST")
fun lay(m: Map<String, Any?>, to: File, main: File) {
    fun put(f: File, b: Any?) { if (b is ByteArray) { f.parentFile.mkdirs(); f.writeBytes(b) } }
    for ((t, b) in m["file:slots"] as Map<String, ByteArray>) put(File(to, "slots/$t"), b)
    for ((t, b) in m["file:blobs"] as Map<String, ByteArray>) put(File(to, "blobs/$t"), b)
    put(File(main, "vault.bin"), m["file:main"]); put(File(main, "main.log"), m["file:mainLog"]); put(File(main, "activity.bin"), m["file:activity"])
    // Apple's copy of the roster says which device this is; the Kotlin one has the last package's number instead (MainRoster, SharedContainer.swift).
    (m["file:mainRoster"] as ByteArray?)?.let { put(File(main, "roster.json"), String(it).replace(Regex("\"seq\":[0-9]+"), "\"device\":1").toByteArray()) }
    put(File(main, "roster.count"), "1".toByteArray())
    put(File(main, "inbox.log"), m["file:inboxLog"]); put(File(main, "uses.bin"), m["file:uses"])
}

@Suppress("UNCHECKED_CAST")
/** back <version> <vault0 or vault1 of that version's folder> <the app's folder, or the home in it> [logins made in the app, 1]: what the Blood app left there, opened by the released version. */
fun back(dir: File, n: String, made: File, app: File, more: Int = 1) {
    val v = versions(dir, listOf(n)).getValue(n); val net = Net()
    val m = java.io.ObjectInputStream(File(made, "export.ser").inputStream()).use { it.readObject() } as HashMap<String, Any?>
    fun all(d: String) = LinkedHashMap<String, ByteArray>().also { o -> File(app, d).listFiles().orEmpty().filter { it.isFile && !it.name.startsWith(".") && it.name.matches(Regex("[0-9a-f]+")) }.forEach { f -> o[f.name] = f.readBytes() } }
    m["file:slots"] = all("slots"); m["file:blobs"] = all("blobs")
    for ((k, f) in mapOf("main" to "main/vault.bin", "mainLog" to "main/main.log", "activity" to "main/activity.bin", "quick" to "quick.bin", "quickMemo" to "quick-memo.bin", "decoyQuick" to "quick-decoy.bin", "uses" to "main/uses.bin"))
        if (m.containsKey("file:$k")) m["file:$k"] = File(app, f).takeIf { it.exists() }?.readBytes()
    val d = v.call("import", "Back", net, m, mutableListOf<String>())!!; val key = v.call("key", File(made, "code.txt").readText(), PASS)
    val was = File(made, "shown.tsv").readLines().associate { l -> l.split("\t").let { it[0] to String(Base64.getDecoder().decode(it[1])) } }
    val now = v.text("dump", v.call("open", d, key, File(made, "name.txt").readText())!!); v.call("lock", d)
    val new = now.keys.filter { it.startsWith("entries/") && it !in was }
    check(new.size == more && (more == 0 || new.count { now.getValue(it).contains("Back-1!word") } == 1)) { "$n: the $more logins made in the Blood app: ${new.size}" }
    for ((k, x) in was) if (k.startsWith("entries/") || k.startsWith("bytes/") || k.startsWith("pending/") || k == "decoy" || k == "shared") check(now[k] == x) { "$n: $k after the app\n" + apart(x, now[k]) }
    if (m["file:quick"] != null && more > 0) check((v.call("get", d, "back.example") as List<*>).any { "$it".contains("Back-1!word") }) { "$n: Get does not find the login made in the app" }
}

// desk <out> <versions> <seed> <logins>: the same vaults as the released desktop app itself writes them on a disk, by its own DesktopStore, and moves them into homes.
//   flat (26.6: what it leaves; later: before the first start), waiting (a save made while locked), and of 26.7 and later homes, two
// deskback <version> <vault0 or vault1> <the store's folder> <flat, 0 or 1>: opened again through that store.
@Suppress("UNCHECKED_CAST")
fun desk(dir: File, out: File, names: List<String>, seed: Long, logins: Int) {
    val all = versions(dir, names)
    for (n in names) {
        val v = all.getValue(n); val net = Net(); val here = File(out, n).also { it.mkdirs() }
        val made = List(2) { i ->
            val d = if (i == 0) v.call("device", "Old", net)!! else v.call("import", "Old", net, first(here).filterKeys { it.startsWith("key:") }, mutableListOf<String>())!!
            val name = if (i == 0) "first vault" else "second vault"
            val code = v.map("solo", d, name, PASS)["code"] as String
            v.call("fill", d, seed + i, logins); v.call("quick", d); v.call("lock", d)
            val s = v.call("openRaw", d, v.call("key", code, PASS), name)!!; val shown = v.text("dump", s); v.call("close", s)
            keep(File(here, "vault$i"), code, name, shown, v.map("export", d)); d
        }
        val m = first(here); val keys = scalar(m["key:quick"]) + scalar(m["key:identity"]) + (m["key:mldsa"] as ByteArray)
        for (k in listOf("flat", "waiting") + if (n == "v26.6") emptyList() else listOf("homes", "two")) {
            val f = File(here, k); f.mkdirs(); File(f, "test-key").writeBytes(keys); val at = f.path
            if (k == "waiting") v.call("saveLocked", made[0], "waiting.example", "w", "typed while locked")
            v.call("toDisk", made[0], at, null)
            if (k == "homes" || k == "two") { v.call("moveIn", at); v.call("home", at, 0, "gold", true) }
            if (k == "two") { v.call("toDisk", made[1], at, 1); v.call("home", at, 1, "teal", true) }
        }
        println("$n: ${File(here, "flat").walk().count { it.isFile }} files at the root")
        net.close()
    }
}
private fun first(here: File) = java.io.ObjectInputStream(File(here, "vault0/export.ser").inputStream()).use { @Suppress("UNCHECKED_CAST") (it.readObject() as HashMap<String, Any?>) }
private fun keep(to: File, code: String, name: String, shown: Map<String, String>, m: Map<String, Any?>) { to.mkdirs()
    File(to, "code.txt").writeText(code); File(to, "name.txt").writeText(name)
    File(to, "shown.tsv").writeText(shown.entries.joinToString("\n") { (k, y) -> k + "\t" + Base64.getEncoder().encodeToString(y.toByteArray()) })
    java.io.ObjectOutputStream(File(to, "export.ser").outputStream()).use { it.writeObject(HashMap(m)) } }

@Suppress("UNCHECKED_CAST")
fun deskback(dir: File, n: String, made: File, app: File, home: String, more: Int = 1) {
    val v = versions(dir, listOf(n)).getValue(n); val net = Net()
    val m = java.io.ObjectInputStream(File(made, "export.ser").inputStream()).use { it.readObject() } as HashMap<String, Any?>
    if (home != "flat") check(v.call("stuck", app.path) == false) { "$n: the released app says that it cannot read its storage" }
    returned(v, n, made, v.call("fromDisk", net, m, app.path, home.toIntOrNull())!!, true, app.name.endsWith("waiting") || app.name.endsWith("homes"), more)
}
/** A store that a build of ours wrote under the released names, its vault opened here with the picture key alone, one login added, and written there again. */
@Suppress("UNCHECKED_CAST")
fun older(dir: File, n: String, made: File, app: File, picture: File, name: String, decoy: Boolean) {
    val v = versions(dir, listOf(n)).getValue(n); val net = Net()
    val m = java.io.ObjectInputStream(File(made, "export.ser").inputStream()).use { it.readObject() } as HashMap<String, Any?>
    val d = v.call("fromDisk", net, m, app.path, null)!!
    val s = v.call("open", d, v.call("keyOfPicture", picture.readBytes()), name)!!
    println("opened, ${v.text("dump", s).keys.count { it.startsWith("entries/") }} entries")
    v.call("addLogin", s, "older.example", "you", "Older-1!word")
    if (decoy) println("the decoy's slot written: ${v.call("inDecoy", s)}")
    v.call("lock", d)
    // What this version does not know by name it leaves where it is; its slots it writes whole.
    File(app, "slots").deleteRecursively(); v.call("toDisk", d, app.path, null)
}
private fun returned(v: Version, n: String, made: File, d: Any, quick: Boolean, waits: Boolean = false, more: Int = 1) {
    val key = v.call("key", File(made, "code.txt").readText(), PASS)
    if (quick && more > 0) check((v.call("get", d, "back.example") as List<*>).any { "$it".contains("Back-1!word") }) { "$n: Get does not find the login made in the app" }
    val was = File(made, "shown.tsv").readLines().associate { l -> l.split("\t").let { it[0] to String(Base64.getDecoder().decode(it[1])) } }
    val now = v.text("dump", v.call("open", d, key, File(made, "name.txt").readText())!!); v.call("lock", d)
    // One made while locked in the released app: taken in as a login, or it waits for the person to look at it.
    if (waits) check(now.any { (k, x) -> (k.startsWith("entries/") || k.startsWith("pending/")) && x.contains("waiting.example") && x.contains("typed while locked") }) { "$n: the save that waited is lost" }
    val new = now.keys.filter { it.startsWith("entries/") && it !in was && !now.getValue(it).contains("waiting.example") }
    check(new.size == more && (more == 0 || new.count { now.getValue(it).contains("Back-1!word") } == 1)) { "$n: the $more logins made in the Blood app: ${new.size}" }
    for ((k, x) in was) if (k.startsWith("entries/") || k.startsWith("bytes/") || k.startsWith("pending/") || k == "decoy" || k == "shared") check(now[k] == x) { "$n: $k after the app\n" + apart(x, now[k]) }
}

@Suppress("UNCHECKED_CAST")
fun folders(dir: File, out: File, names: List<String>, seed: Long, logins: Int) {
    val all = versions(dir, names)
    for (n in names) {
        val v = all.getValue(n); val net = Net(); val here = File(out, n).also { it.mkdirs() }
        val d = v.call("device", "Old", net)!!
        val code = v.map("solo", d, "first vault", PASS)["code"] as String
        v.call("fill", d, seed, logins); v.call("quick", d); v.call("lock", d)
        val s = v.call("openRaw", d, v.call("key", code, PASS), "first vault")!!
        val shown = v.text("dump", s); v.call("close", s)
        val m = v.map("export", d)
        // The second vault of 26.7 and later: the same device and keys, a home of its own.
        val e = v.call("import", "Old", net, m.filterKeys { it.startsWith("key:") }, mutableListOf<String>())!!
        val code2 = v.map("solo", e, "second vault", PASS)["code"] as String
        v.call("fill", e, seed + 1, logins); v.call("lock", e)
        val s2 = v.call("openRaw", e, v.call("key", code2, PASS), "second vault")!!; val shown2 = v.text("dump", s2); v.call("close", s2)
        val m2 = v.map("export", e)
        val keys = scalar(m["key:quick"]) + scalar(m["key:identity"]) + (m["key:mldsa"] as ByteArray)
        for (k in listOf("flat", "homes", "two")) { val f = File(here, k); f.mkdirs(); File(f, "test-key").writeBytes(keys)
            if (k == "flat") lay(m, f, File(f, "main")) else {
                // The quick store's names are at the group's root in the Blood app; there is no app group here, so homes/0 has them all.
                lay(m, File(f, "homes/0"), File(f, "homes/0/main")); File(f, "homes/moved").writeBytes(ByteArray(0)); File(f, "homes/0/home.json").writeText("{\"v\":1,\"colour\":\"gold\"}")
                if (k == "two") { lay(m2, File(f, "homes/1"), File(f, "homes/1/main")); File(f, "homes/1/home.json").writeText("{\"v\":1,\"colour\":\"teal\"}"); File(f, "front").writeText("1") } } }
        for ((i, x) in listOf(Triple(code, shown, m), Triple(code2, shown2, m2)).withIndex()) { val to = File(here, "vault$i").also { it.mkdirs() }
            File(to, "code.txt").writeText(x.first); File(to, "name.txt").writeText(if (i == 0) "first vault" else "second vault")
            File(to, "shown.tsv").writeText(x.second.entries.joinToString("\n") { (k, y) -> k + "\t" + Base64.getEncoder().encodeToString(y.toByteArray()) })
            java.io.ObjectOutputStream(File(to, "export.ser").outputStream()).use { it.writeObject(HashMap(x.third)) } }
        println("$n: ${shown.keys.count { it.startsWith("entries/") }} entries")
        net.close()
    }
}
