// A co-signer's stored state, written and read by two engines: the released app's and the one with wear/kept.patch. The same program is compiled with each.
//   make FILE     a state of a fresh test vault, its bytes as this engine writes them
//   again FILE OUT     read by this engine, written again, and its part key used: the bytes, and what an agreement with a fixed key gives
//   broken FILE   each of many damaged copies: refused or read, and never another end of the program
import com.vulti.engine.*
import uniffi.vulti_ffi.*
import java.io.File

private fun sha(b: ByteArray) = java.security.MessageDigest.getInstance("SHA-256").digest(b).joinToString("") { "%02x".format(it) }.take(16)

fun main(a: Array<String>) {
    when (a[0]) {
        "make" -> {
            val m = Device("Phone", LocalNet()); m.biometrics()
            val setup = OneDevice.prepare(m.vaults.locate("wrist"), ownIdentity(m.identity)); val s = OneDevice.commit(m.vaults, setup)
            val n = a[2].toInt(); repeat(n) { i -> s.add("site$i.example", "a\"l\\ \u00e9\u2028$i", "pw", "", totp = Totp("JBSWY3DPEHPK3PXP", "", "", 6u, 30u, TotpAlgorithm.SHA1, 0u, false)) }
            val state = s.slot.state!!; val share = KeyShare.fromBytes(state.share); val seed = newEnrollSeed(); val key = PartKey.make()
            val both = byteArrayOf(state.deviceId.toByte(), setup.qrKey.deviceId().toByte()).also { it.sort() }
            val parts = listOf(share, setup.qrKey).map { openEnrollPart(key, key.publicKey, sealEnrollPart(enrollPart(it, both, 6u, seed), key.publicKey)) }
            val pieces = s.cosignerPieces(6).orEmpty().associate { it["entry"] as String to codePieceFrom(it["totp"])!! }
            File(a[1]).writeBytes(CosignerState(enrollCosigner(6u, share.publicShares(), parts), key, state.roster, mapOf(1 to "Al's \"phone\" \u00e9\u2028\u0001"),
                listOf(Vault.fromBytes(state.vault).unlockChallenge()), pieces, share.vaultPublicKey(), if (n % 2 == 0) vaultMark(state.vault) else null).toBytes())
        }
        "again" -> {
            val secrets = MemorySecrets(); val b = File(a[1]).readBytes(); val first = CosignerState.from(b.copyOf()); secrets.kept[first.account] = b.copyOf()
            val store = CosignerStore(secrets); val st = store.all().single(); val other = PartKey.from(ByteArray(97).also { it[31] = 1; G.copyInto(it, 32) })
            val one = st.partKey.ecdh(G); check(one.contentEquals(first.partKey.ecdh(G))); store.save(st.with(st.pieces)); val out = secrets.kept[first.account]!!
            File(a[2]).writeBytes(out); println("${sha(out)} ${sha(one)} ${st.id} ${st.epoch} ${st.owners.keys} ${st.pieces.size} ${st.mark} ${sha(st.partKey.toBytes())} ${other.toBytes().size}")
        }
        "broken" -> {
            val b = File(a[1]).readBytes(); val r = java.util.Random(5); val seen = java.util.TreeMap<String, Int>()
            repeat(a[2].toInt()) { i ->
                val c = when (i % 4) { 0 -> b.copyOf(r.nextInt(b.size)); 1 -> b.copyOf().also { val j = r.nextInt(b.size); it[j] = r.nextInt(256).toByte() }; 2 -> b + 32; else -> b.copyOf().also { val j = r.nextInt(60); it[j] = r.nextInt(256).toByte() } }
                val k = try { CosignerState.from(c).account; "read" } catch (e: Exception) { "refused" }; println("$i $k"); seen[k] = (seen[k] ?: 0) + 1
            }
            System.err.println(seen)
        }
    }
    System.exit(0)
}

/** P-256's base point: what an agreement with it gives is the key's own public x. */
private val G = ("04" + "6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296" + "4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5").chunked(2).map { it.toInt(16).toByte() }.toByteArray()
