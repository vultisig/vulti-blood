package com.vulti.blood;

import android.content.Context;

import java.io.File;
import java.math.BigInteger;
import java.nio.file.Files;
import java.security.AlgorithmParameters;
import java.security.KeyFactory;
import java.security.PrivateKey;
import java.security.Signature;
import java.security.spec.ECGenParameterSpec;
import java.security.spec.ECParameterSpec;
import java.security.spec.ECPoint;
import java.security.spec.ECPrivateKeySpec;
import java.security.spec.ECPublicKeySpec;
import java.util.Arrays;

import javax.crypto.KeyAgreement;

/**
 * FOR TESTS ALONE, in the place of the real one (apk.sh, TEST_KEYS=1): the keys lie open in the files `test-key` (the quick key, the identity's, the
 * seed; 32 bytes each) and `test-points` (the public points of the first two), so that a test vault made elsewhere opens here. No app may have this.
 */
final class DeviceKeys {
    private static byte[] all, points;
    private DeviceKeys() {}

    static synchronized byte[] begin(Context c, boolean vaultHere, byte[] fresh) throws Exception {
        all = Files.readAllBytes(new File(c.getNoBackupFilesDir(), "test-key").toPath());
        points = Files.readAllBytes(new File(c.getNoBackupFilesDir(), "test-points").toPath());
        byte[] out = new byte[2 + 65 + 32 + 65];
        out[1] = 1;
        System.arraycopy(points, 65, out, 2, 65);
        System.arraycopy(all, 64, out, 67, 32);
        System.arraycopy(points, 0, out, 99, 65);
        return out;
    }
    private static ECParameterSpec p256() throws Exception { AlgorithmParameters p = AlgorithmParameters.getInstance("EC"); p.init(new ECGenParameterSpec("secp256r1")); return p.getParameterSpec(ECParameterSpec.class); }
    private static PrivateKey key(int at) throws Exception { return KeyFactory.getInstance("EC").generatePrivate(new ECPrivateKeySpec(new BigInteger(1, Arrays.copyOfRange(all, at, at + 32)), p256())); }
    static byte[] sign(byte[] message) throws Exception { Signature s = Signature.getInstance("SHA256withECDSA"); s.initSign(key(32)); s.update(message); return s.sign(); }
    /** The network's identities, in the open too. */
    private static File network(Context c, String name) { return new File(c.getNoBackupFilesDir(), name); }
    static byte[] network(Context c, boolean iroh) throws Exception { File f = network(c, iroh ? "test-network-iroh" : "test-network"); return f.isFile() ? Files.readAllBytes(f.toPath()) : new byte[0]; }
    static void network(Context c, boolean iroh, byte[] plain) throws Exception { Files.write(network(c, iroh ? "test-network-iroh" : "test-network").toPath(), plain); }
    static boolean any() { return false; }
    static boolean orphaned(Context c) { return false; }
    static byte[] quietly(Context c) { return points == null ? new byte[0] : Arrays.copyOf(points, 65); }
    /** One key for both: the vault was made elsewhere, by one. */
    static byte[] agree(byte[] b, boolean slot) throws Exception {
        KeyAgreement a = KeyAgreement.getInstance("ECDH");
        a.init(key(0));
        a.doPhase(KeyFactory.getInstance("EC").generatePublic(new ECPublicKeySpec(new ECPoint(new BigInteger(1, Arrays.copyOfRange(b, 1, 33)), new BigInteger(1, Arrays.copyOfRange(b, 33, 65))), p256())), true);
        return a.generateSecret();
    }
}
