// The released app's engine (26.9) as one device on the real internet, told what to do by lines on its input (people.py): what Peer.kt is for the lab. Compiled with the
// released app's own android/engine-test, whose Device this is: its files are in memory, its keys in software, and its local network has nobody on it. Nothing of its
// network is replaced: its own relay choice, its own relays, its own addresses. Each answer ends with this machine's time of day in ms.
import com.vulti.engine.*
import uniffi.vulti_ffi.*
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

object Released {
    private fun until(seconds: Int, good: () -> Boolean): Boolean { val end = System.currentTimeMillis() + seconds * 1000L; while (!good()) { if (System.currentTimeMillis() > end) return false; Thread.sleep(5) }; return true }
    @JvmStatic fun main(args: Array<String>) {
        val d = Device(args[0], LocalNet(), 600_000, EngineConfig())
        var out = LinkedBlockingQueue<Outcome>()
        var heard: Heard? = null; var made: Outcome? = null
        fun say(s: String) = println("$s @${System.currentTimeMillis()}")
        fun end(o: Outcome?): String = when (o) {
            // The new vault's key screens follow, over the same connection: the picture that opens it goes whole to the other device.
            is Outcome.SetupDone -> { heard = hear(o); made = o; "made" }
            is Outcome.SetupHosted -> { heard = hear(o); made = o; "made" }
            null -> "no: nothing came"
            else -> if (d.adopt(o)) "unlocked ${d.link!!.way} ${d.link!!.route}" else "end ${o::class.simpleName}"
        }
        say("open tailcat=${Tailcat.available} iroh=${Iroh.available}")
        while (true) {
            val a = (readLine() ?: break).split("\t")
            try { say(when (a[0]) {
                "address" -> Iroh.split(d.vaults.tailcat()!!.address(waitMs = 30_000) ?: "").let { "${it.first != null} ${until(20) { Iroh.split(d.vaults.tailcat()!!.address() ?: "").second != null }}" }
                "setup" -> { d.setupQrs.clear(); out = d.async { d.biometrics(); it.hostSetup(d.vaults.locate(a[1]), if (a.size > 2) a[2].toInt() else 2) }; d.setupQrs.poll(40, TimeUnit.SECONDS)!!.second }
                "host" -> { d.qrs.clear(); out = d.host(a[1]); d.qrs.poll(40, TimeUnit.SECONDS)!! }
                "setup-third" -> d.setupQrs.poll(90, TimeUnit.SECONDS)!!.second
                // A member, with the lines of checks/net/members/Fleet.kt: sharing with another person by a code, and what that person's device does.
                "mark" -> { val v = d.vault!!; v.setShared(v.contents.entries.first { it.host == a[1] }, true); "shared" }
                "mark-file" -> { val v = d.vault!!; v.setShared(v.contents.entries.first { it.file?.label == a[1] }, true); "shared" }
                "member-has-file" -> "${until(a[2].toInt()) { d.store.memberBlobs.values.any { it.size >= a[1].toInt() } }}"
                "share" -> { d.auto.paused = true; d.qrs.clear(); d.asked.clear(); out = d.hostShare(); d.qrs.poll(30, TimeUnit.SECONDS)!! }
                "yes" -> { val who = d.asked.poll(60, TimeUnit.SECONDS); d.engine.answerShare(true); "asked ${who != null}" }
                "join" -> { d.auto.paused = true; out = d.shareScan(a[1]); "scanned" }
                "shared" -> { val o = out.poll(120, TimeUnit.SECONDS); d.auto.paused = false; d.auto.refresh(); "end ${o?.javaClass?.simpleName}" }
                "connected" -> "${until(a[2].toInt()) { Connections.now().any { it.name == a[1] } }} ${Connections.now().map { it.name + ":" + it.way }}"
                "save" -> { d.biometrics(); d.quick.saveLocked(a[1], "ada", a[2], null); d.auto.refresh(); "saved" }
                "gets" -> "${until(a[3].toInt()) { d.biometrics(); d.quick.find(a[1]).any { it.password == a[2] } }}"
                "change" -> { val v = d.vault!!; val e = v.contents.entries.first { it.host == a[1] }; v.edit(e, e.host, e.username, a[2], e.notes, e.quick, e.totp); "changed" }
                "member-asks" -> "${d.auto.askCode(a[1], "ada") != null}"
                "member-asked" -> "${until(a[1].toInt()) { d.codeAsks.isNotEmpty() }}"
                "give" -> "${d.auto.giveCodeOf(d.codeAsks.last().id, d.vault!!.contents.entries.first { it.host == a[1] }.totp!!) != null}"
                "off" -> { d.auto.stop(); "off" }
                // Add device: the first code for the vault's other device, the second for the new one.
                "add-device" -> { d.addQrs.clear(); out = d.addDevice(a[1]); d.addQrs.poll(40, TimeUnit.SECONDS)!!.second }
                "add-second" -> d.addQrs.poll(90, TimeUnit.SECONDS)!!.second
                "scan" -> { out = d.scan(a[1]); "scanned" }
                "end" -> end(out.poll(a[1].toLong(), TimeUnit.SECONDS))
                // As the app makes it: a gallery picture of a[1] x a[2] with the key in it, and the PNG sent.
                "picture" -> {
                    val l = linkOf(made)!!; val (w, h) = a[1].toInt() to a[2].toInt(); val key = l.startHiding()!!
                    val m = (0 until 6).firstNotNullOf { i -> try { Emergency.hide(key, Emergency.galleryPicture(2 + 6 * i, w, h), w, h) } catch (_: PictureCantHoldException) { null } }
                    val png = pngOf(pictureImage(m.rgba, m.width.toInt(), m.height.toInt())); l.hidden(true); l.sendPicture(png); "sent ${png.size}"
                }
                "picture-came" -> "${until(a[1].toInt()) { heard!!.pictures.isNotEmpty() }} ${heard!!.pictures.firstOrNull()?.third?.size}"
                "picture-everywhere" -> "${until(a[1].toInt()) { heard!!.everywhere.isNotEmpty() }}"
                "keys-done" -> { linkOf(made)?.close(); (made as? Outcome.SetupHosted)?.vault?.lock(); (made as? Outcome.SetupDone)?.vault?.lock(); "closed" }
                "add" -> { d.vault!!.add(a[1], "zed", a[2], ""); "added" }
                "has" -> "${until(a[3].toInt()) { d.entries().any { it.host == a[1] && it.password == a[2] } }}"
                "count" -> "${d.entries().size}"
                "add-code" -> { d.vault!!.add(a[1], "ada", if (a.size > 2) a[2] else "Test-1!code", "", totp = totpFromSecret("JBSWY3DPEHPK3PXP", "Test", "ada")); "added" }
                "file" -> { d.vault!!.addFile(a[1], a[1], "application/octet-stream", randomBytes(a[2].toInt()), ""); "added" }
                "has-file" -> "${until(a[2].toInt()) { d.entries().firstOrNull { it.file?.label == a[1] }?.let { d.vault!!.hasFile(it) } == true }}"
                // A Get on a locked device sends its half of the code; the open one shows it.
                "ask" -> { d.biometrics(); val mine = d.quick.lookup(a[1]).single().totp!!; val n = "piece ${mine.piece}"; d.auto.sendCodePiece(a[1], "ada", mine); n }
                "asked" -> "${until(a[2].toInt()) { d.codePieces.any { it.first == a[1] } }}"
                "ready" -> "${until(a[2].toInt()) { d.biometrics(); try { d.quick.lookup(a[1]).size == 1 } catch (e: Exception) { false } }}"
                "auto" -> { d.auto.start(); "started" }
                "met" -> "${until(a[1].toInt()) { d.liveAutoLinks().isNotEmpty() }} ${d.liveAutoLinks().map { it.way + " " + it.route }}"
                "way" -> "${d.link?.let { it.way + " " + it.route }} auto ${d.liveAutoLinks().map { it.way + " " + it.route }}"
                "lock" -> { d.lock(); "locked" }
                "counts" -> NetTrial.line(NetTrial.Way.IROH) + "; " + NetTrial.line(NetTrial.Way.TAILCAT)
                else -> "?"
            }.replace("\n", " ")) } catch (e: Throwable) { say("threw $e") }
        }
        kotlin.system.exitProcess(0)
    }
}
