// reach <version> <folder>: a released device, as shipped, and the Blood APP (vulti-ui, a process of its own; reach.py starts both): by which ways does it get there?
import com.google.zxing.*
import com.google.zxing.common.HybridBinarizer
import java.io.File
import java.net.InetSocketAddress

fun read(f: File): String {
    val end = System.currentTimeMillis() + 90_000
    while (!f.exists() || f.length() == 0L) { if (System.currentTimeMillis() > end) error("no ${f.name}"); Thread.sleep(50) }
    // The app is writing it, maybe: again until it reads.
    while (true) try {
        val i = javax.imageio.ImageIO.read(f) ?: throw NotFoundException.getNotFoundInstance(); val px = i.getRGB(0, 0, i.width, i.height, null, 0, i.width)
        return MultiFormatReader().decode(BinaryBitmap(HybridBinarizer(RGBLuminanceSource(i.width, i.height, px))), mapOf(DecodeHintType.PURE_BARCODE to true, DecodeHintType.POSSIBLE_FORMATS to listOf(com.google.zxing.BarcodeFormat.QR_CODE))).text
    } catch (e: Exception) { if (System.currentTimeMillis() > end) throw e; Thread.sleep(100) }
}

fun reach(dir: File, n: String, at: File) {
    val v = versions(dir, listOf(n)).getValue(n); val net = Net(); val lib = v.call("relay", File(at, "region.json").readText()) as Boolean
    println("$n: tailcat's library ${if (lib) "loads" else "does NOT load"}")
    val here = InetSocketAddress("127.0.0.1", 47823)
    val d = v.call("deviceReal", "Released", net, true)!!
    fun go(what: String, code: String, local: Boolean): Any? {
        if (local) net.advertised.put("Blood app", here) else net.advertised.clear()
        val t = System.nanoTime(); val r = v.map("outcome", v.call("scan", d, code))
        println("$what: ${r["kind"]} ${r["text"]} after ${(System.nanoTime() - t) / 1_000_000} ms"); return if (r["kind"] == "Failed") null else r
    }
    val first = File(at, "first").readText().trim()
    var qr = read(File(at, "two.png")); println("the app's setup code: ${v.call("wayOf", qr)}")
    val made = go("setup by $first", if (first == "local") v.call("withoutTailcat", qr) as String else qr, first == "local")
    check(made != null) { "setup by $first" }; if (made == null) return
    v.call("lock", d); println("it keeps of the app: ${v.call("ways", d, VAULT, null, false)}")
    for ((i, way) in File(at, "then").readText().trim().split(",").withIndex()) {
        qr = read(File(at, "open$i.png"))
        val bare = v.call("withoutTailcat", qr) as String
        val r = when (way) {
            "local" -> { go("unlock on the local network", bare, true) }
            // Nothing on the local network, no tailcat address anywhere: the kept Tailscale address and the fixed port alone.
            "tailscale" -> { v.call("ways", d, VAULT, listOf("100.64.0.7"), true); go("unlock by the kept Tailscale address", bare, false) }
            "tailcat" -> { v.call("ways", d, VAULT, emptyList<String>(), false); go("unlock by tailcat", qr, false) }
            else -> error(way)
        } as Map<*, *>?
        check(r != null && v.call("adopt", d, r) == true) { "unlock by $way" }
        if (r != null) { val s = v.call("session", d)!!; val end = System.currentTimeMillis() + 20_000
            while (System.currentTimeMillis() < end && !(v.call("logins", s) as Map<*, *>).containsValue("Reach-1!word")) Thread.sleep(50)
            check((v.call("logins", s) as Map<*, *>).containsValue("Reach-1!word")) { "by $way: the login made in the app does not arrive" }
            Thread.sleep(500) }
        v.call("lock", d); println("  it keeps of the app: ${v.call("ways", d, VAULT, null, false)}")
    }
}
/** The other way round: the released device makes the vault and shows the codes, the app scans them; by tailcat, whose address is in the code. Each makes a login that the other must get. */
fun hosted(dir: File, n: String, at: File) {
    val v = versions(dir, listOf(n)).getValue(n); val net = Net(); v.call("relay", File(at, "region.json").readText())
    val d = v.call("deviceReal", "Released", net, true)!!
    fun shown(name: String, text: Any?) { File(at, "$name.part").writeText(text as String); File(at, "$name.part").renameTo(File(at, "$name.txt")) }
    println("$n: its address ${if ((v.call("tcOf", d) as String?).isNullOrEmpty()) "is not there" else "is known"}")
    val h = v.call("hostSetup", d, VAULT, 2); val qr = v.call("code", d, "setup") as String?
    check(qr != null) { "no setup code" }; if (qr == null) return
    println("its setup code: ${v.call("wayOf", qr)}"); shown("setup", qr)
    val r = v.map("outcome", h); println("setup shown by $n, scanned by the app: ${r["kind"]} ${r["text"]}")
    check(r["kind"] != "Failed") { "setup shown by $n" }; if (r["kind"] == "Failed") return
    v.call("lock", d); v.call("saveLocked", d, "released.example", "late", "Made-1!there")
    for (i in 0..1) {
        val u = v.call("hostUnlock", d, VAULT); shown("open$i", v.call("code", d, "unlock")); val o = v.map("outcome", u)
        println("unlock $i shown by $n, scanned by the app: ${o["kind"]} ${o["text"]}")
        check(o["kind"] != "Failed" && v.call("adopt", d, o) == true) { "unlock $i shown by $n" }; if (o["kind"] == "Failed") return
        val s = v.call("session", d)!!; val end = System.currentTimeMillis() + 20_000; val want = "App-$i!word"
        while (System.currentTimeMillis() < end && !(v.call("logins", s) as Map<*, *>).containsValue(want)) Thread.sleep(50)
        check((v.call("logins", s) as Map<*, *>).containsValue(want)) { "the login made in the app does not arrive, unlock $i" }
        Thread.sleep(1500); v.call("lock", d)
    }
}
const val VAULT = "reach test"
