// The phone's side of a phone and its watch over Bluetooth, for two emulators (or a phone in the hand): the released engine, the released app's own
// BluetoothLink and DeviceRadio, and vaults made for the test. No screen of the phone app. What it finds goes to the log under "pair".
//   am start -n org.vulti.blood.pair/com.vulti.pair.Phone [--el slow 20]       the watch app must be in front on the paired watch; Yes is pressed there
package com.vulti.pair

import Device
import LocalNet
import android.app.Activity
import android.bluetooth.BluetoothManager
import android.os.Bundle
import android.util.Log
import com.vulti.app.BluetoothLink
import com.vulti.app.DeviceRadio
import com.vulti.engine.*
import uniffi.vulti_ffi.*
import java.io.ByteArrayOutputStream
import java.io.OutputStream
import java.io.PrintStream
import java.util.concurrent.TimeUnit

class Phone : Activity() {
    private val again = java.util.concurrent.LinkedBlockingQueue<String>()
    override fun onNewIntent(i: android.content.Intent) { super.onNewIntent(i); i.getStringExtra("again")?.let { again.put(it) } }
    private fun say(s: String) { Log.i("pair", s) }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        System.setProperty("java.io.tmpdir", cacheDir.path)
        System.setOut(PrintStream(object : OutputStream() { val l = ByteArrayOutputStream(); @Synchronized override fun write(b: Int) { if (b == 10) { say(l.toString()); l.reset() } else l.write(b) } }, true))
        Thread(null, { try { run() } catch (e: Throwable) { say("STOPPED $e ${e.stackTrace.take(4)}") }; say("END") }, "pair", 8L shl 20).start()
    }

    private fun run() {
        var failed = 0; var n = 0
        fun check(ok: Boolean, what: String) { n++; if (!ok) failed++; say((if (ok) "ok    " else "FAIL  ") + what) }
        fun within(s: Long, c: () -> Boolean): Boolean { val end = System.nanoTime() + s * 1_000_000_000; while (System.nanoTime() < end) { if (c()) return true; Thread.sleep(200) }; return c() }
        val adapter = getSystemService(BluetoothManager::class.java).adapter
        // --es bond ADDRESS: pairs with it first, for emulators; both sides are then asked on their screens.
        intent.getStringExtra("bond")?.let { a -> val d = adapter.getRemoteDevice(a); say("pairing: ${d.createBond()}"); check(within(300) { d.bondState == android.bluetooth.BluetoothDevice.BOND_BONDED }, "paired") }
        say("Bluetooth ${adapter.isEnabled}, paired with ${adapter.bondedDevices.map { "${it.name} class ${it.bluetoothClass?.majorDeviceClass}" }}")
        val m = Device("Test Phone", LocalNet())
        m.biometrics()
        val setup = OneDevice.prepare(m.vaults.locate("wrist"), ownIdentity(m.identity))
        val s = OneDevice.commit(m.vaults, setup)
        val e = s.add("solo.example", "ann", "pw-solo", "")
        s.add("bank.example", "al", "pw", "", totp = Totp("JBSWY3DPEHPK3PXP", "", "", 6u, 30u, TotpAlgorithm.SHA1, 0u, false))
        say("a vault for the test is made")
        lateinit var phone: CosignPhone
        lateinit var bt: BluetoothLink
        bt = BluetoothLink(this, watch = false) { phone.setActive(bt.reachable) }
        phone = CosignPhone(bt.link, { m.identity }, m.vaults, DeviceRadio(applicationContext), { m.name }, {
            say("session: ${phone.connected}; helpers: ${m.vaults.mainRoster()?.cosigners?.map { "${it.id}${if (it.gone) " gone" else ""}" }}") })
        bt.setOn(true)
        check(within(300) { bt.reachable }, "Bluetooth: the watch app takes the connection")
        val added = m.async { it.hostWatch(s, phone, setup.qrKey, emptyList()) }.poll(600, TimeUnit.SECONDS)
        check(added is Outcome.WatchAdded, "the watch is added, after Yes on it (${(added as? Outcome.WatchAdded)?.entry?.let { "${it.id} ${it.name}" } ?: added})")
        if (added !is Outcome.WatchAdded) return
        check(within(120) { phone.connect(); phone.connected == added.entry.id }, "a session opens by itself")
        phone.sendPieces(s); Thread.sleep(3_000)
        val mine = s.codePieces(s.contents.entries).first { it.host == "bank.example" }.totp!!
        check(within(60) { phone.code(mine)?.secret == "JBSWY3DPEHPK3PXP" }, "a one-time code with the watch's piece")
        s.lock()
        fun unlock(name: String): VaultSession? {
            m.biometrics(); val at = m.vaults.locate(name); val t = System.nanoTime()
            val h = phone.unlock(at.slot.state!!)
            say("asked the watch: ${if (h == null) "no answer" else "answered, near by ${h.near}"} after ${(System.nanoTime() - t) / 1_000_000} ms")
            return h?.let { m.vaults.openWithPartial(at, it.partial, it.cosigner.id) } ?: run { at.close(); null }
        }
        var tries = 0; var v: VaultSession? = null
        while (v == null && tries++ < 10) v = unlock("wrist")
        check(v != null && !v.isDecoy && v.entry(e.id)?.password == "pw-solo", "the vault opens with the watch, at try $tries"); v?.lock()
        tries = 0; v = null
        while (v == null && tries++ < 10) v = unlock("another name")
        check(v != null && v.isDecoy, "another name opens the decoy, at try $tries"); v?.lock()
        // --ez keep true: stays, and asks the watch again at each further `am start ... --es again WHY`, as after another build was installed there.
        if (intent.getBooleanExtra("keep", false)) {
            say("$n checks, $failed failed; the watch is kept")
            while (true) {
                val why = again.poll(1, TimeUnit.SECONDS)
                val live = m.vaults.mainRoster()!!.cosigners.filter { !it.gone }.map { it.id }
                if (why == null && live.isNotEmpty()) continue
                if (live.isEmpty()) { check(unlock("wrist") == null, "the watch said that it stopped: it is asked no more"); say("$n checks, $failed failed"); return }
                check(within(300) { phone.connect(); phone.connected == added.entry.id }, "$why: a session with $live")
                tries = 0; v = null
                while (v == null && tries++ < 10) v = unlock("wrist")
                check(v != null && !v.isDecoy && v.entry(e.id)?.password == "pw-solo", "$why: the vault opens, at try $tries"); v?.lock()
                check(within(60) { phone.code(mine)?.secret == "JBSWY3DPEHPK3PXP" }, "$why: a one-time code with the watch's piece")
                say("$n checks, $failed failed; asked again")
            }
        }
        m.vaults.changeCosigners { CosignerEntry.removing(added.entry.id, it) }; phone.removed(added.entry.id)
        check(unlock("wrist") == null, "removed on the phone, it opens nothing")
        bt.setOn(false)
        say("$n checks, $failed failed")
    }
}
