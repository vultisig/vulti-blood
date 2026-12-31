// A released device with two vaults (26.7 and later: "homes"), as that app has it: one identity, one network address, one listener, two homes. HomePhone of the
// engine's own HomesTests.kt has the same parts; this one is with tailcat and the times as shipped, but looks for its devices every 5 s, as Driver.kt's do.
// Compiled into a version's driver where its engine-test has homes (jar.sh). What it does with an open vault goes through Driver.kt.
import com.vulti.engine.*
import uniffi.vulti_ffi.*
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

class Two : Side {
    private lateinit var phone: Phone

    private class Phone(val name: String, val net: LocalNet) {
        val config = EngineConfig(tailcat = true, autoDialMs = 5_000)
        val identity = SoftwareIdentity()
        val key = WindowKey(2_000)
        val files = MemoryHomes()
        val homes = Homes(files, key) { v -> QuickTier(v, key, authWindowMs = 2_000, publicKey = { key.publicKey }) }
        val auto = AutoSync(identity, { homes.all.map { it.vaults } }, net.syncAdvertiser(), net.syncBrowser(name), name, object : AutoSyncListener {}, config, { key.publicKey }, front = { homes.front.vaults })
        val qrs = LinkedBlockingQueue<String>()
        var vault: VaultSession? = null
        var link: Link? = null
        fun home(n: Int) = homes.home(n) ?: homes.addSecond()!!.also { check(it.number == n) }
        fun biometrics() { key.authenticate(); homes.all.forEach { it.quick.approved() } }
        fun run(home: Home, body: (Engine) -> Outcome): LinkedBlockingQueue<Outcome> {
            val q = LinkedBlockingQueue<Outcome>()
            val e = Engine(identity, home.vaults, net.finder, net.advertiser(), name, object : EngineListener {
                override fun onQr(qr: String) { qrs.put(qr) }
                override fun onAddQr(step: Int, qr: String) { qrs.put(qr) }
            }, config, home.quick, { key.publicKey })
            thread(name = "two", isDaemon = true) { q.put(try { body(e) } catch (x: Throwable) { Outcome.Failed("threw $x") }) }
            return q
        }
        fun lock() { val h = homes.front; link?.bye(); vault?.lock(); h.quick.locked(); link = null; vault = null; auto.setUnlocked(null) }
    }

    override fun call(op: String, vararg a: Any?): Any? {
        if (op == "new") { phone = Phone(a[0] as String, a[1] as LocalNet).also { p -> p.homes.all.forEach { it.vaults.ensureSlots() }; p.auto.start() }; return null }
        val p = phone; val h = p.home(a[0] as Int)
        return when (op) {
            // <home> <name> <passphrase>: a vault on this device alone, opened; its code.
            "solo" -> { p.lock(); p.biometrics(); val s = OneDevice.prepare(h.vaults.locate(a[1] as String), ownIdentity(p.identity)); val code = s.qr(a[2] as String, s.vaultName); OneDevice.commit(h.vaults, s).lock()
                if (h.number == 1) check(p.homes.keepNew(h)) { "the second home does not stay" }; code }
            // With the key alone: <home> <key> <name>.
            "open" -> { p.lock(); p.homes.bringToFront(h.number); p.biometrics(); val r = Emergency.recover(h.vaults, h.vaults.locate(a[2] as String), a[1] as EmergencyKey); p.vault = r.vault; r.vault.homeHint = h.number; p.auto.setUnlocked(r.vault); null }
            "hostAdd" -> { p.lock(); p.homes.bringToFront(h.number); p.qrs.clear(); p.biometrics(); val r = Emergency.recover(h.vaults, h.vaults.locate(a[2] as String), a[1] as EmergencyKey); r.vault.lock()
                p.run(h) { p.biometrics(); it.addDeviceWithKey(h.vaults.locate(a[2] as String), r.emergency) } }
            "hostUnlock" -> { p.lock(); p.homes.bringToFront(h.number); p.qrs.clear(); p.run(h) { p.biometrics(); it.host(h.vaults.locate(a[1] as String)) } }
            "scan" -> { p.lock(); p.homes.bringToFront(h.number); p.run(h) { val s = readScan(a[1] as String); p.biometrics(); it.answer(s, h.vaults.locate(s.vaultName)) } }
            "code" -> p.qrs.poll(20, TimeUnit.SECONDS)
            "adopt" -> { val u = (a[1] as Map<*, *>)["of"] as? Outcome.Unlocked ?: return false
                p.vault = u.vault; p.link = u.link; u.vault.homeHint = h.number; u.link.start(); p.auto.setUnlocked(u.vault, u.link); true }
            // Add device made the vault's key anew: <home> <outcome> <passphrase> <name>, its code.
            "newKey" -> sealEmergencyKey(((a[1] as Map<*, *>)["of"] as Outcome.AddedDevice).key!!, a[2] as String, a[3] as String)
            "session" -> p.vault
            "lock" -> { p.lock(); null }
            else -> error("no such op: $op")
        }
    }
}
