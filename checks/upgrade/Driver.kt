// What the controller asks of one version of the released engine (or of the engine of 3f6bfc16 over the Blood core).
// Compiled once with each version's own sources and its engine-test, unchanged; only Java types cross to the controller.
import com.vulti.engine.*
import uniffi.vulti_ffi.*
import java.lang.reflect.Modifier
import java.net.InetSocketAddress
import java.security.KeyPair
import java.util.Random
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

class Driver : Side {
    private fun field(o: Any, name: String) = generateSequence<Class<*>>(o.javaClass) { it.superclass }
        .firstNotNullOf { c -> c.declaredFields.firstOrNull { it.name == name } }.apply { isAccessible = true }

    /** This version's LocalNet with the maps of [n], and told of what other versions advertise. */
    private val nets = ConcurrentHashMap<Net, LocalNet>()
    private fun net(n: Net) = nets.computeIfAbsent(n) {
        LocalNet().also { l ->
            // Its own advertiser puts into the shared maps; those tell every version's browsers, so its own list is emptied.
            field(l, "advertised").set(l, n.advertised); field(l, "autoAds").set(l, n.autoAds)
            val told = java.util.concurrent.CopyOnWriteArrayList<Pair<(SyncInstance) -> Unit, (String) -> Unit>>()
            field(l, "browsers").set(l, object : java.util.concurrent.CopyOnWriteArrayList<Any?>() {
                @Suppress("UNCHECKED_CAST") override fun add(element: Any?): Boolean = told.add(element as Pair<(SyncInstance) -> Unit, (String) -> Unit>)
                override fun remove(element: Any?): Boolean = told.remove(element)
                override fun iterator(): MutableIterator<Any?> = mutableListOf<Any?>().iterator()
            })
            n.heard.add(object : Net.Heard {
                override fun found(name: String, at: InetSocketAddress) = told.forEach { it.first(SyncInstance(name, at)) }
                override fun lost(name: String) = told.forEach { it.second(name) }
            })
        }
    }

    // ---- what a device keeps, as bytes: the files by the names of MemoryStore, and its keys
    private val simple = setOf(ByteArray::class.java, java.lang.Boolean.TYPE)
    private fun kept() = MemoryStore::class.java.declaredFields.filter {
        !Modifier.isStatic(it.modifiers) && (it.type in simple && it.name != "failInbox" || Map::class.java.isAssignableFrom(it.type))
    }.onEach { it.isAccessible = true }

    private fun export(d: Device): Map<String, Any?> {
        val out = java.util.TreeMap<String, Any?>()
        synchronized(d.store) {
            for (f in kept()) out["file:" + f.name] = when (val v = f.get(d.store)) { is Map<*, *> -> LinkedHashMap(v); is ByteArray -> v.copyOf(); else -> v }
            for (n in listOf("next", "clock")) out["file:$n"] = field(d.store, n).get(d.store)
        }
        out["key:identity"] = field(d.identity, "pair").get(d.identity)
        out["key:mldsa"] = d.identity.seed
        out["key:quick"] = field(d.key, "pair").get(d.key)
        return out
    }

    // ---- the released desktop app's own store on a disk (DesktopStore.kt, Fs.kt of that tag, unchanged; build.sh): this only calls it
    private fun disk(path: String, home: Int?): DeviceStore {
        val at = java.nio.file.Path.of(path); val c = Class.forName("com.vulti.desktop.core.DesktopStore")
        if (home != null) return homes(path).let { h -> h.javaClass.getMethod("open", Integer.TYPE).invoke(h, home) as DeviceStore }
        return c.constructors.firstOrNull { it.parameterCount == 1 }?.newInstance(at) as DeviceStore?
            ?: c.getField("Companion").get(null).let { it.javaClass.getMethod("flat", java.nio.file.Path::class.java).invoke(it, at) as DeviceStore }
    }
    private fun homes(path: String): Any = Class.forName("com.vulti.desktop.core.DesktopHomes").constructors.first().newInstance(java.nio.file.Path.of(path))
    private fun names(d: Device, f: String) = (field(d.store, f).get(d.store) as Map<*, *>).keys.map { it as String }
    /** Everything a store keeps, by the calls of the interface, into another. */
    private fun copy(a: DeviceStore, b: DeviceStore, slots: Collection<String>, blobs: Collection<String>) {
        // A new device has fillers already.
        if (a.hasSlots()) { if (b.hasSlots()) b.deleteAllSlots(); b.createSlots(slots.associateWith { a.readSlot(it)!! }) }
        val calls = DeviceStore::class.java.methods
        for (l in calls) if (l.name.startsWith("load") && l.parameterCount == 0 && l.returnType == ByteArray::class.java && l.name != "loadTailcat")
            calls.firstOrNull { it.name == "save" + l.name.substring(4) && it.parameterCount == 1 }?.let { s -> (l.invoke(a) as ByteArray?)?.let { v -> s.invoke(b, v) } }
        b.setNoVaultMark(a.noVaultMark())
        for (id in blobs) a.readBlob(id)?.let { b.writeBlob(id, it) }
        val notes = a.inboxNotes(); val meta = a.inboxMeta(); val peers = a.inboxPeerNotes()
        for ((id, x) in a.inbox()) b.addInbox(x, notes[id], meta[id], peers[id])
    }

    /** A device of this version with what another had. Returns it; the names it has no place for go into [lost]. */
    @Suppress("UNCHECKED_CAST")
    private fun import(name: String, n: Net, m: Map<String, Any?>, lost: MutableList<String>): Device {
        val d = Device(name, net(n))
        val own = kept().associateBy { it.name } + listOf("next", "clock").associateWith { field(d.store, it) }
        synchronized(d.store) {
            for ((k, v) in m) if (k.startsWith("file:")) {
                val f = own[k.substring(5)]
                if (f == null) { if (v != null && v != false && (v as? Map<*, *>)?.isEmpty() != true) lost.add(k.substring(5)); continue }
                val there = f.get(d.store)
                when {
                    there is MutableMap<*, *> -> { (there as MutableMap<Any?, Any?>).clear(); there.putAll((v as? Map<Any?, Any?>).orEmpty()) }
                    v is Map<*, *> -> f.set(d.store, LinkedHashMap(v))
                    else -> f.set(d.store, if (v is ByteArray) v.copyOf() else v)
                }
            }
        }
        val id = m["key:identity"] as KeyPair
        field(d.identity, "pair").set(d.identity, id); field(d.identity, "pub").set(d.identity, toX963(id.public)); d.identity.seed = (m["key:mldsa"] as ByteArray).copyOf()
        val q = m["key:quick"] as KeyPair
        field(d.key, "pair").set(d.key, q); field(d.key, "publicKey").set(d.key, toX963(q.public))
        return d
    }

    // ---- everything a vault shows, as text, one line for each value
    private fun plain(v: Any?): String = when (v) {
        null -> "-"
        is ByteArray -> hex(v)
        is String -> Json.write(mapOf("" to v)).let { it.substring(4, it.length - 1) }
        is Enum<*>, is Number, is Boolean, is UInt, is ULong, is UByte -> v.toString()
        is List<*> -> v.joinToString(",", "[", "]") { plain(it) }
        is Map<*, *> -> v.entries.map { plain(it.key) + ":" + plain(it.value) }.sorted().joinToString(",", "{", "}")
        else -> fields(v).joinToString(",", "(", ")") { (n, x) -> "$n=" + plain(x) }
    }
    private val shape = ConcurrentHashMap<Class<*>, List<java.lang.reflect.Field>>()
    private fun fields(v: Any) = shape.computeIfAbsent(v.javaClass) { c ->
        c.declaredFields.filter { !Modifier.isStatic(it.modifiers) }.onEach { it.isAccessible = true }.sortedBy { it.name }
    }.map { f -> f.name to f.get(v).let { x -> if (x is Int && f.type == java.lang.Integer.TYPE) x.toUInt() else if (x is Long && f.type == java.lang.Long.TYPE) x.toULong() else x } }

    private fun sha(b: ByteArray) = hex(java.security.MessageDigest.getInstance("SHA-256").digest(b))

    private fun dump(s: VaultSession): Map<String, String> {
        val out = java.util.TreeMap<String, String>()
        for ((n, v) in fields(s.contents)) {
            if (n == "list") continue        // a number of the running program (3f6bfc16)
            if (v is List<*> && v.any { it != null && it !is String }) {
                if (v.size > 0) out["$n.count"] = v.size.toString()
                v.forEachIndexed { i, x -> out[n + "/" + when (x) { is Entry -> x.id; is PendingSave -> x.record; is RecentUse -> x.id; is ActivityEvent -> x.id; else -> i.toString() }] = plain(x) }
            } else out[n] = plain(v)
        }
        for (e in s.contents.entries) if (e.file != null) out["bytes/${e.id}"] = s.readFile(e)?.let { "${it.size} ${sha(it)}" } ?: "missing"
        val st = s.slot.state!!
        out["slot.vault"] = hex(st.vault); out["slot.roster"] = plain(st.roster); out["slot.names"] = plain(st.names); out["slot.device"] = st.deviceId.toString()
        out["slot.addrs"] = plain(st.addrs); out["slot.tcs"] = plain(st.tcs); out["slot.tcsAt"] = plain(st.tcsAt); out["slot.share"] = sha(st.share)
        out["slot.backup"] = st.backup?.json()?.let { Json.write(it) } ?: "-"; out["slot.auto"] = st.autoBackup?.json()?.let { Json.write(it) } ?: "-"
        out["slot.prev"] = st.prev?.json()?.let { Json.write(it) } ?: "-"; out["slot.keyUnchecked"] = plain(st.keyUnchecked)
        out["recent"] = plain(s.recent)
        out["log"] = hex(s.fingerprint())
        out["csv"] = String(s.loginsCsv(), Charsets.UTF_8)
        return out
    }

    // ---- content of every kind, from a seed
    private val texts = listOf("plain", "with space", "Ünïcödé – ß", "日本語のメモ", "emoji 👩‍👩‍👧‍👦 🔑", "line\nbreak\r\nand\ttab", "\"quoted\" \\ back/slash", "e\u0301 combining", "\u202Ertl\u202C", "null\u0000byte", "a,b;c\"d", "")
    private fun Random.text(max: Int = 40) = if (nextInt(3) == 0) texts[nextInt(texts.size)] else CharArray(nextInt(max + 1)) { (33 + nextInt(94)).toChar() }.concatToString()
    private fun Random.bytes(n: Int) = ByteArray(n).also { nextBytes(it) }
    private fun Random.b32(n: Int) = CharArray(n) { "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"[nextInt(32)] }.concatToString()
    private fun Random.totp(): Totp = totpFromSecret(b32(listOf(16, 32, 52)[nextInt(3)]), text(12), text(12)).copy(
        digits = listOf(6, 7, 8)[nextInt(3)].toUByte(), period = listOf(30u, 60u, 15u)[nextInt(3)], algorithm = TotpAlgorithm.entries[nextInt(3)], alone = nextInt(4) == 0)

    private fun Random.login(i: Int, now: Long): Entry {
        val t = (now - 86_400L * nextInt(900)).toULong()
        val e = Entry(newEntryId(), "site$i.example", "user" + text(12).filter { it >= ' ' }, text() + "p", text(80), nextInt(3) != 0, t, t, false)
        return e.copy(
            totp = if (nextInt(4) == 0) totp() else null,
            passkey = if (nextInt(8) == 0) passkeyCreate("site$i.example", bytes(1 + nextInt(64)), "u$i", "User $i", t) else null,
            passwordHistory = List(if (nextInt(5) == 0) 1 + nextInt(4) else 0) { k -> PastPassword("old$k" + text(), t - (k + 1).toULong() * 1000u) },
            loginUrl = if (nextInt(6) == 0) "https://site$i.example/login" else null,
            ownerCode = nextInt(20) == 0,
            retiredAt = if (nextInt(15) == 0) t else 0u,
            secondFactor = if (nextInt(6) == 0) SecondFactor(listOf("sms", "key", "email", "app", "other")[nextInt(5)], text(20)) else null,
            label = if (nextInt(6) == 0) listOf("Work", "Home", "Bank")[nextInt(3)] else "",
            altHosts = if (nextInt(8) == 0) listOf("alt$i.example", "alt-$i.example.org") else listOf())
    }
    private fun Random.item(): Triple<String, String, Map<String, String>> {
        val k = Items.kinds[nextInt(Items.kinds.size)]
        return Triple(k.kind, text(20), k.fields.filter { nextInt(4) != 0 }.associate { f -> f.key to if (f.choices.isNotEmpty()) f.choices[nextInt(f.choices.size)] else if (f.date) "2031-0${1 + nextInt(9)}-14" else text(30) })
    }

    /** One vault with everything in it: [n] logins besides, all by the engine's own calls. */
    private fun fill(d: Device, s: VaultSession, seed: Long, n: Int) {
        val r = Random(seed); val now = nowSeconds()
        s.addAll(List(n) { r.login(it, now) })
        for (k in Items.kinds) for (all in listOf(true, false)) s.addItem(k.kind, if (all) "All of ${k.kind}" else r.text(20),
            k.fields.filter { all || r.nextInt(2) == 0 }.associate { f -> f.key to if (f.choices.isNotEmpty()) f.choices[r.nextInt(f.choices.size)] else if (f.date) "2030-12-31" else r.text(30) + "x" },
            r.text(200), if (k.kind == "note") listOf("", "Trips/2026", "Ünï")[r.nextInt(3)] else "")
        repeat(20) { val (k, t, f) = r.item(); s.addItem(k, t, f, r.text(300)) }
        for ((i, size) in listOf(0, 1, 15, 4096, 65_535, 65_536, 700_000).withIndex()) s.addFile("file $i", "f$i.bin", "application/octet-stream", r.bytes(size), r.text(), listOf("", "Papers", "Papers/2026")[i % 3])
        val jpeg = { byteArrayOf(-1, -40) + r.bytes(3000) }
        s.saveItem(null, "card", "With photos", mapOf("number" to "4111111111111111", "cardholder" to "Test Person"), "n", emptyList(), listOf(jpeg(), jpeg()))
        s.saveItem(null, "identity", "Licence", mapOf("document" to "Driver's licence", "number" to "D1"), "", emptyList(), listOf(jpeg(), jpeg(), jpeg()))
        val all = s.contents.entries.filter { it.file == null && it.item == null }.sortedBy { it.host }
        // Edits, a history, labels, deletions.
        all.take(6).forEachIndexed { i, e -> s.edit(e, e.host, e.username, "changed$i", e.notes + "!", e.quick, e.totp) }
        all.drop(6).take(2).forEach { s.delete(it) }
        s.contents.entries.first { it.file?.label == "file 2" }.let { s.delete(it) }
        s.contents.entries.firstOrNull { it.id == all.getOrNull(8)?.id }?.let { s.setRetired(it, true) }
        s.contents.entries.firstOrNull { it.id == all.getOrNull(9)?.id }?.let { s.setLabel(it, "Müller") }
        // Waiting saves, of a new login and of a changed one.
        val old = s.contents.entries.first { it.id == all[0].id }
        s.propose(login(old.host, old.username, "proposed", true, now + 5))
        s.propose(login("waiting.example", "w", "proposed too", true, now + 6))
        // What the decoy shows, members of each kind with choices of their own, a bot with a grant.
        if (s.decoySlot != null) s.contents.entries.filter { it.file == null && it.item == null && !it.deleted }.take(3).forEach { s.setInDecoy(it, true) }
        for ((i, k) in listOf("phone", "mac", "agent").withIndex())
            s.addMember(SharedMember(newEntryId(), "Member $i", if (k == "agent") "phone" else k, toX963(p256Pair().public), if (k == "mac") ByteArray(0) else SoftwareIdentity().let { ownIdentity(it) }, if (k == "mac") 502u else 0u, now.toULong(), agent = k == "agent"))
        val m = s.sharedState().members
        s.setShareKind("note", true); s.setShareAll(true)
        s.setOwnChoice(m[0].id, true); s.setShared(s.contents.entries.first { !it.deleted && it.item?.kind == "wifi" }, true, m[0].id)
        s.setAskFirst(m[2].id, true); s.saveGrant(m[2].id, MemberGrant(newEntryId(), listOf(all[1].id), 1u, "deploy", now.toULong(), (now + 3600).toULong()))
        // Uses, a backup's mark, an automatic backup, names and addresses of others.
        all.drop(10).take(12).forEachIndexed { i, e -> s.noteUsedAt(mapOf(e.id to now - i * 1000L)) }
        s.shareRecent()
        s.note("shared", "a note of the log")
        s.slot.setBackedUp(s.contents.entries, now - 100); s.slot.setAutoBackup(AutoBackup("/some/folder ü", "b.vultibackup"))
        s.slot.remember(2, "Other ü", listOf("100.64.0.7"), null)
    }

    /** One random change by a person at this device. */
    private fun step(s: VaultSession, r: Random, at: Long): List<String> {
        val gone = mutableListOf<String>()
        val live = s.contents.entries.filter { !it.deleted }.sortedBy { it.id }
        fun any(p: (Entry) -> Boolean) = live.filter(p).let { if (it.isEmpty()) null else it[r.nextInt(it.size)] }
        val login = { e: Entry -> e.file == null && e.item == null }
        when (r.nextInt(20)) {
            0, 1, 2 -> s.addAll(listOf(r.login(r.nextInt(40), at)))
            3, 4, 5, 6 -> any(login)?.let { s.edit(it, it.host, it.username, "pw" + r.text(), r.text(), r.nextBoolean(), it.totp) }
            7 -> any(login)?.let { s.edit(it, it.host, it.username, it.password, it.notes, it.quick, if (it.totp == null) r.totp() else null) }
            8, 9 -> any { true }?.let { e -> s.delete(e); gone += e.id; e.item?.let { gone += itemPhotos(it) } }
            10 -> r.item().let { (k, t, f) -> s.addItem(k, t, f, r.text()) }
            11, 12 -> any { it.item != null }?.let { e -> s.editItem(e, r.text(20), r.item().third, r.text()) }
            13 -> any(login)?.let { s.setRetired(it, it.retiredAt == 0uL) }
            14 -> any(login)?.let { s.propose(login(it.host, it.username, "from outside" + r.nextInt(3), true, at)) }
            15 -> s.contents.pending.sortedBy { it.record }.firstOrNull()?.let { p ->
                val to = p.matches.firstOrNull { id -> s.entry(id)?.deleted == false }
                // Refused where the login went meanwhile, by the released versions alone too: the app says so and nothing changes.
                try { s.resolve(p, when (r.nextInt(3)) { 0 -> SaveResolution.Reject; 1 -> SaveResolution.AddAsNew; else -> if (to != null) SaveResolution.Update(to) else SaveResolution.AddAsNew }) } catch (_: VultiException.NotFound) {} }
            16 -> any(login)?.let { s.setLabel(it, listOf("", "Work", "Eigenes")[r.nextInt(3)]) }
            17 -> any { true }?.let { s.noteUsedAt(mapOf(it.id to at)); s.shareRecent() }
            18 -> { val may = shareableKinds(s.contents.entries); any { it.id in may }?.let { s.setShared(it, r.nextBoolean()) } }
            19 -> if (r.nextBoolean()) s.addFile("f" + r.nextInt(9), "a.bin", "x/y", r.bytes(r.nextInt(5000)), "") else any { it.file != null }?.let { s.editFile(it, r.text(10), r.text()) }
        }
        return gone
    }

    private fun outcome(q: Any?): Outcome = @Suppress("UNCHECKED_CAST") (q as LinkedBlockingQueue<Outcome>).poll(90, TimeUnit.SECONDS) ?: Outcome.Failed("the controller waited 90 s")
    /** What an outcome says, and any vault or key in it. */
    private fun said(o: Outcome): Map<String, Any?> = fields(o).toMap().also { f ->
        // A setup, a new key, a rename may end with the vault open here. The app shows it; this one locks it at once: a second session of the
        // same vault, left open, would write its older log over what the next one saved.
        if (o !is Outcome.Unlocked) f.values.filterIsInstance<VaultSession>().forEach { it.lock() }
    }.mapValues { it.value }.let { f ->
        mapOf("kind" to o.javaClass.simpleName, "text" to (if (o is Outcome.Failed) o.reason else ""), "of" to o) + f.filterValues { it is KeyShare || it is VaultSession || it is EmergencyKey } }

    override fun call(op: String, vararg a: Any?): Any? {
        val d = a.getOrNull(0) as? Device
        return when (op) {
            "device" -> Device(a[0] as String, net(a[1] as Net))
            // As the apps are: tailcat on, any interface; what is on the local network is what the controller says.
            "deviceReal" -> Device(a[0] as String, net(a[1] as Net), config = EngineConfig(tailcat = a[2] as Boolean, autoDialMs = 5_000))
            "net" -> net(a[0] as Net)
            // The relay a device of the test would have found nearest: ours, on this machine (DERPRegion).
            "relay" -> { val o = Tailcat; field(o, "relay").set(null, Json.parse(a[0] as String)); field(o, "relayAt").set(null, System.currentTimeMillis()); Tailcat.available }
            "tcOf" -> d!!.vaults.tailcat()?.address(waitMs = 30_000)
            // What it keeps of device 1's ways, changed: its Tailscale addresses, its tailcat address.
            "ways" -> { d!!.biometrics(); @Suppress("UNCHECKED_CAST") d.vaults.slot(a[1] as String).let { s -> val st = s.state!!; val was = "addrs ${st.addrs} tcs ${st.tcs.mapValues { it.value.take(4) + "..." + it.value.length }}"
                (a[2] as List<String>?)?.let { x -> s.save(s.state!!.with(addrs = mapOf(1 to x))) }; if (a[3] == true) s.save(s.state!!.with(tcs = emptyMap())); s.close(); was } }
            // The code without its tailcat address, as from a device that has none.
            "withoutTailcat" -> (a[0] as String).let { t -> val q = splitQr(t); if (q.tailcat.isEmpty()) t else qrWithVault(q.qr, q.vaultName) }
            "wayOf" -> splitQr(a[0] as String).tailcat.let { if (it.isEmpty()) "none" else "tailcat, ${it.length} letters, iroh part: ${Iroh.split(it).second != null}" }
            "export" -> export(d!!)
            "import" -> @Suppress("UNCHECKED_CAST") import(a[0] as String, a[1] as Net, a[2] as Map<String, Any?>, a[3] as MutableList<String>)
            // A vault on one device: its name, the code's text and passphrase.
            "solo" -> { var picture: ByteArray? = null; d!!.biometrics(); val s = OneDevice.prepare(d.vaults.locate(a[1] as String), ownIdentity(d.identity)); val code = s.qr(a[2] as String, s.vaultName); if (a.getOrNull(3) == true) picture = hiddenPng(s.picture); val v = OneDevice.commit(d.vaults, s); d.vault = v; mapOf("code" to code, "png" to picture) }
            "key" -> Emergency.open(a[0] as String, a[1] as String)
            "open" -> { val r = recoverWith(d!!, a[1] as EmergencyKey, a[2] as String); d.vault = r.vault; r.vault }
            "openRaw" -> recoverWith(d!!, a[1] as EmergencyKey, a[2] as String).vault
            "openWithShare" -> recoverWith(d!!, a[1] as EmergencyKey, a[2] as String).let { it.vault.lock(); mapOf("share" to it.emergency) }
            "session" -> d!!.vault
            "isDecoy" -> (a[0] as VaultSession).isDecoy
            "fill" -> fill(d!!, d.vault!!, a[1] as Long, a[2] as Int)
            "dump" -> dump(a[0] as VaultSession)
            "ready" -> (a[0] as VaultSession).ready
            "ensureReady" -> (a[0] as VaultSession).ensureReady()
            "ids" -> (a[0] as VaultSession).contents.entries.filter { !it.deleted }.map { it.id }
            // Every password the vault shows, by where: a login's own and its earlier ones, a waiting save's.
            "logins" -> (a[0] as VaultSession).contents.entries.filter { !it.deleted && it.file == null && it.item == null }.associate { it.id to it.password }
            "passwords" -> (a[0] as VaultSession).contents.let { c -> c.entries.flatMap { e -> e.passwordHistory.map { it.password } + e.password } + c.pending.map { it.password } }.toSet()
            "count" -> (a[0] as VaultSession).contents.entries.size
            // Changes whose result is known: a password changed twelve times, a login retired, a card with three photos. Their ids.
            "known" -> { val s = a[0] as VaultSession; val now = nowSeconds()
                fun of(h: String) = s.contents.entries.first { it.host == h && !it.deleted }
                s.addAll(listOf(login("changed.example", "k", "p0", true, now), login("retired.example", "k", "kept", true, now)))
                for (i in 1..12) of("changed.example").let { s.edit(it, it.host, it.username, "p$i", it.notes, it.quick, it.totp) }
                s.setRetired(of("retired.example"), true)
                s.saveItem(null, "card", "Three photos", mapOf("number" to "4111111111111111"), "", emptyList(), List(3) { byteArrayOf(-1, -40, it.toByte()) })
                listOf(of("changed.example").id, of("retired.example").id, s.contents.entries.first { it.item?.title == "Three photos" }.id) }
            "step" -> step(a[0] as VaultSession, a[1] as Random, nowSeconds() + (a[2] as Long))
            "summary" -> (a[0] as VaultSession).summary()
            "sketch" -> (a[0] as VaultSession).sketch()
            "bySummary" -> (a[0] as VaultSession).deltaPartsFor(a[1] as ByteArray)
            "bySketch" -> (a[0] as VaultSession).answerSketch(a[1] as ByteArray, a[2]!!)
            "take" -> (a[0] as VaultSession).takeDelta(a[1] as ByteArray)
            "settle" -> (a[0] as VaultSession).settle()
            "fingerprint" -> hex((a[0] as VaultSession).fingerprint())
            // A big one, as an import makes it; and a vault with no change but these.
            "many" -> { val r = Random(a[1] as Long); val now = nowSeconds(); (a[0] as VaultSession).addAll(List(a[2] as Int) { r.login(it, now) }) }
            // Sharing: the owner's vault is open here; the member has none.
            "hostShare" -> { d!!.qrs.clear(); d.asked.clear(); d.hostShare() }
            "shareScan" -> d!!.shareScan(a[1] as String)
            "asked" -> d!!.asked.poll(8, TimeUnit.SECONDS)
            "answerShare" -> d!!.engine.answerShare(a[1] as Boolean)
            "isMember" -> d!!.vaults.isMember()
            // The logins a member was given, as it has them; and what the owner says it shares.
            "given" -> { d!!.biometrics(); d.quick.sharedLogins().orEmpty().map { plain(listOf(it.id, it.host, it.username, it.password, it.notes)) }.sorted() }
            "shares" -> (a[0] as VaultSession).let { s -> val ids = s.sharedIds(); s.contents.entries.filter { it.id in ids && it.file == null && it.item == null && !it.deleted && it.host.isNotEmpty() }.map { plain(listOf(it.id, it.host, it.username, it.password, it.notes)) }.sorted() }
            // Each login of this site: "id|user|password|shared", and each save for it that waits for a yes.
            "ofSite" -> (a[0] as VaultSession).let { s -> val ids = s.sharedIds(); s.contents.entries.filter { it.host == a[1] && !it.deleted }.map { "${it.id}|${it.username}|${it.password}|${it.id in ids}" }.sorted() + s.contents.pending.filter { it.host == a[1] }.map { "to review: ${it.username}|${it.password}" } }
            "shareLogins" -> (a[0] as VaultSession).setShareAll(a[1] as Boolean)
            "removeMembers" -> (a[0] as VaultSession).let { s -> s.sharedState().members.forEach { s.removeMember(it.id) } }
            // Passkeys while locked: the sign-in is checked by this version, with the public half that the other made.
            "passkeys" -> { d!!.biometrics(); d.quick.passkeys(a[1] as String, emptyList()).map { plain(it) }.sorted() }
            "createPasskey" -> { d!!.biometrics(); plain(d.quick.createPasskey(a[1] as String, "pk user", byteArrayOf(1, 2, 3), emptyList())) }
            "signIn" -> { d!!.biometrics(); val hash = ByteArray(32) { it.toByte() }; val pk = d.quick.passkeys(a[1] as String, emptyList()).first(); val s = passkeyAssert(pk, hash)
                val pub = passkeyRegister(pk, hash).publicKeySpki
                java.security.Signature.getInstance("SHA256withECDSA").run { initVerify(java.security.KeyFactory.getInstance("EC").generatePublic(java.security.spec.X509EncodedKeySpec(pub))); update(s.authenticatorData + hash); verify(s.signature) } }
            // One field of a login changed, the rest as it is here; and what a login has of the two.
            "deleteLogin" -> (a[0] as VaultSession).let { s -> s.delete(s.entry(a[1] as String)!!); null }
            "editPassword" -> (a[0] as VaultSession).let { s -> val e = s.entry(a[1] as String)!!; s.edit(e, e.host, e.username, a[2] as String, e.notes, e.quick, e.totp) }
            "editNotes" -> (a[0] as VaultSession).let { s -> val e = s.entry(a[1] as String)!!; s.edit(e, e.host, e.username, e.password, a[2] as String, e.quick, e.totp) }
            "two" -> (a[0] as VaultSession).entry(a[1] as String)?.let { listOf(it.password, it.notes) + it.passwordHistory.map { p -> p.password } }
            "missing" -> (a[0] as VaultSession).missingBlobs()
            "blob" -> (a[0] as VaultSession).blobFor(a[1] as String)
            "putBlob" -> (a[0] as VaultSession).storeBlob(a[1] as String, a[2] as ByteArray)
            "close" -> (a[0] as VaultSession).lock()
            "lock" -> { d!!.lock(); d.vault = null; Unit }
            "quick" -> { d!!.rebuildQuick(); Unit }
            // What a locked Get finds: the same fields in each version.
            "get" -> { d!!.biometrics(); d.quick.find(a[1] as String).map { plain(it) }.sorted() }
            // On a disk by the released desktop app's own code: all of a device's store at the root or in a home; the move into homes; which is in front; back again.
            "toDisk" -> { copy(d!!.store, disk(a[1] as String, a[2] as Int?), names(d, "slots"), names(d, "blobs")); null }
            "moveIn" -> homes(a[0] as String).let { it.javaClass.getMethod("moveIn").invoke(it) }
            "home" -> homes(a[0] as String).let { h -> val f = { n: String, k: Int -> h.javaClass.methods.first { it.name == n && it.parameterCount == k } }
                f("saveInfo", 2).invoke(h, a[1] as Int, "{\"v\":1,\"colour\":\"${a[2]}\"}".toByteArray()); if (a[3] == true) f("saveFront", 1).invoke(h, "${a[1]}".toByteArray()) }
            "stuck" -> homes(a[0] as String).let { it.javaClass.getMethod("stuck").invoke(it) }
            "fromDisk" -> @Suppress("UNCHECKED_CAST") { val new = import("Back", a[0] as Net, (a[1] as Map<String, Any?>).filterKeys { it.startsWith("key:") }, mutableListOf())
                val s = disk(a[2] as String, a[3] as Int?); val base = java.io.File(a[2] as String, if (a[3] == null) "." else "homes/${a[3]}")
                fun there(n: String) = java.io.File(base, n).list().orEmpty().filter { x -> x.all { it in "0123456789abcdef" } }
                copy(s, new.store, there("slots"), there("blobs")); new }
            "addLogin" -> { (a[0] as VaultSession).addAll(listOf(login(a[1] as String, a[2] as String, a[3] as String, true, nowSeconds()))); null }
            // One login more or less in the decoy: this writes the decoy's slot as well.
            "inDecoy" -> { val s = a[0] as VaultSession; val had = s.decoySlot != null; s.setInDecoy(s.contents.entries.first { !it.deleted && it.file == null && it.item == null }, true); had }
            "saveLocked" -> { d!!.biometrics(); d.quick.saveLocked(a[1] as String, a[2] as String, a[3] as String, null).id }
            "saveLockedItem" -> { d!!.biometrics(); d.quick.saveLockedItem("card", a[1] as String, mapOf("number" to "378282246310005"), "locked").id }
            "unsynced" -> d!!.vaults.unsyncedCount()
            "backup" -> java.io.ByteArrayOutputStream().also { (a[0] as VaultSession).writeBackup(it, a[1] as Boolean) }.toByteArray()
            // What a released app says of a restore that it refuses.
            "describe" -> RestoreOnNewDevice.describe(a[0] as Throwable)
            "restore" -> plain((a[0] as VaultSession).restoreBackup(java.io.ByteArrayInputStream(a[1] as ByteArray)))
            "restoreNew" -> { d!!.biometrics(); val b = a[1] as ByteArray
                val p = RestoreOnNewDevice.prepare(RestoreOnNewDevice.head(b.inputStream()), a[2] as EmergencyKey, a[3] as EmergencyKey, d.vaults.locate(a[4] as String), ownIdentity(d.identity)).setup
                val code = p.qr(a[5] as String, p.vaultName); d.vault = OneDevice.commit(d.vaults, p); d.vault!!.restoreBackup(b.inputStream()); code }
            "keyOfPicture" -> keyOfPicture(a[0] as ByteArray)
            // With other devices: each gives a queue for "outcome"; "code" waits for the code to scan.
            "hostSetup" -> { d!!.setupQrs.clear(); d.async { d.biometrics(); it.hostSetup(d.vaults.locate(a[1] as String), a[2] as Int) } }
            "hostUnlock" -> { d!!.qrs.clear(); d.host(a[1] as String) }
            "hostKey" -> { d!!.emergencyQrs.clear(); d.async { d.biometrics(); it.exportEmergencyKey(d.vaults.locate(a[1] as String), a[2] as String) } }
            "hostAdd" -> { d!!.addQrs.clear(); d.addDevice(a[1] as String) }
            "hostAddWithKey" -> { d!!.addQrs.clear(); d.async { d.biometrics(); it.addDeviceWithKey(d.vaults.locate(a[1] as String), a[2] as KeyShare) } }
            "hostRename" -> { d!!.renameQrs.clear(); d.async { d.biometrics(); it.renameVault(d.vaults.locate(a[1] as String), a[2] as String) } }
            "code" -> when (a[1] as String) { "unlock" -> d!!.qrs.poll(6, TimeUnit.SECONDS); else -> when (a[1]) { "setup" -> d!!.setupQrs; "key" -> d!!.emergencyQrs; "add" -> d!!.addQrs; else -> d!!.renameQrs }.poll(6, TimeUnit.SECONDS)?.second }
            "scan" -> d!!.scan(a[1] as String)
            "cancel" -> d!!.engine.cancel()
            "outcome" -> said(outcome(a[0]))
            // Within so many ms, or null.
            "poll" -> (a[0] as LinkedBlockingQueue<*>).poll(a[1] as Long, TimeUnit.MILLISECONDS)?.let { said(it as Outcome) }
            "adopt" -> d!!.adopt((a[1] as Map<*, *>)["of"] as Outcome)
            "sealKey" -> (a[0] as Map<*, *>)["of"].let { o -> field(o!!, "emergency").get(o) }?.let { plain(it) }
            "linked" -> d!!.link?.linked == true || d.liveAutoLinks().isNotEmpty()
            "startAuto" -> { d!!.auto.start(); Unit }
            "stopAuto" -> { d!!.auto.stop(); Unit }
            "epoch" -> epochsOf(d!!, a[1] as String).map { it.toLong() }
            "roster" -> plain(d!!.stored(a[1] as String)?.roster)
            "coreVersion" -> uniffi.vulti_ffi.VultiException::class.java.protectionDomain.codeSource?.location.toString()
            else -> error("no such op: $op")
        }
    }
}
