package com.vulti.blood;

import android.content.Context;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyInfo;
import android.security.keystore.KeyPermanentlyInvalidatedException;
import android.security.keystore.KeyProperties;
import android.security.keystore.UserNotAuthenticatedException;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.math.BigInteger;
import java.nio.charset.StandardCharsets;
import java.nio.channels.FileChannel;
import java.nio.file.Files;
import java.nio.file.StandardOpenOption;
import java.security.AlgorithmParameters;
import java.security.Key;
import java.security.KeyFactory;
import java.security.KeyPairGenerator;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.PublicKey;
import java.security.Signature;
import java.security.cert.Certificate;
import java.security.interfaces.ECPublicKey;
import java.security.spec.ECGenParameterSpec;
import java.security.spec.ECParameterSpec;
import java.security.spec.ECPoint;
import java.security.spec.ECPublicKeySpec;
import java.util.Arrays;

import javax.crypto.Cipher;
import javax.crypto.KeyAgreement;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.GCMParameterSpec;

/**
 * This device's keys in Android's keystore, by the rules and parameters of the app's android/shared/com/vulti/app/Keys.kt:
 * the identity (P-256, signs, asks nobody), the AES key that wraps the identity's ML-DSA seed, and two for P-256 key agreement,
 * for {@link #WINDOW_S} seconds after the person proved who they are: the slot key (StrongBox where there is one), by which a
 * vault's slot is found, and the quick key (TEE) for all else. A stored key is never replaced, and none is made where one is
 * missing on a device with a vault. A keystore that throws is an error, never a missing key.
 * Builds of this app before 2027 had no slot key and found slots by the quick key: app.stored, `slot_of`.
 */
final class DeviceKeys {
    private static final String STORE = "AndroidKeyStore", IDENTITY = "vulti-identity", IDENTITY_PQ = "vulti-identity-pq", SLOT = "vulti-quick", QUICK = "vulti-quick-tee", PQ_FILE = "identity-pq.bin", SLOT_FILE = "slot-key", NETWORK = "vulti-network", NETWORK_FILE = "network.bin", IROH = "vulti-network-iroh", IROH_FILE = "network-iroh.bin";
    static final int WINDOW_S = 15;
    /** What {@link #begin} answers with first. */
    static final byte READY = 0, LOST = 1;
    /** `app.device.QUICK_LOST` */
    private static final String QUICK_LOST = "quick key";

    private DeviceKeys() {}

    private static KeyStore store() throws Exception { KeyStore s = KeyStore.getInstance(STORE); s.load(null); return s; }

    /**
     * READY; 1 where a key of these is software's alone, and 2 more in the released app's place; the identity's point (65), its ML-DSA seed (32) and the quick key's point (65, or
     * nothing: a phone without a lock can hold none); or LOST and the names of what is missing, a line each. `fresh`: 32 random bytes from
     * the core, which become the seed if one is made. Throws: the keystore could not be read or written.
     */
    static synchronized byte[] begin(Context c, boolean vaultHere, byte[] fresh) throws Exception {
        KeyStore ks = store();
        boolean released = Place.released(c), none = absent(new File(Place.files(c), PQ_FILE));
        File file = new File(Place.files(c), PQ_FILE), slots = new File(Place.files(c), SLOT_FILE);
        KeyStore.PrivateKeyEntry had = ks.getEntry(IDENTITY, null) instanceof KeyStore.PrivateKeyEntry e ? e : null;
        // By the slot key a vault's slot is found, and by the quick key one of an earlier build. Android deletes both with the phone's lock; another would leave
        // a vault that nothing finds. The released app's vaults are all by the slot key, and it makes a quick key that is missing. Here the slot key's file says
        // that there was one.
        boolean lost = (released || slots.isFile()) && ks.getCertificate(SLOT) == null || !released && ks.getCertificate(QUICK) == null;
        String missing = vaultHere ? (had == null ? IDENTITY + "\n" : "") + (none ? PQ_FILE + "\n" : "") + (lost ? QUICK_LOST + "\n" : "") : "";
        if (!missing.isEmpty()) {
            byte[] names = missing.getBytes(StandardCharsets.UTF_8), out = new byte[1 + names.length];
            out[0] = LOST;
            System.arraycopy(names, 0, out, 1, names.length);
            return out;
        }
        byte[] seed = none ? made(ks, file, fresh) : opened(ks, file);
        try {
            PublicKey point = had != null ? had.getCertificate().getPublicKey() : make(IDENTITY);
            byte[] quick = quietly(QUICK, true);
            quietly(SLOT, true);
            noted(c);
            ByteArrayOutputStream out = new Wiped(1 + 1 + 65 + 32 + 65);
            out.write(READY);
            out.write((software(ks) ? 1 : 0) + (released ? 2 : 0));
            out.write(x963(point));
            out.write(seed);
            out.write(quick);
            byte[] b = out.toByteArray();
            out.reset();
            return b;
        } finally { Arrays.fill(seed, (byte) 0); }
    }

    /**
     * The identity is in the keystore and the seed's file is not in the folder: this device was in use, for the identity is made once that file is there, and its files went some other
     * way than by the person, who would have taken the keys too. Asked before {@link #begin} where no vault is seen: what is left of it is no new phone's, and stays.
     * Throws: it cannot be told.
     */
    static synchronized boolean orphaned(Context c) throws Exception { return store().getCertificate(IDENTITY) != null && absent(new File(Place.files(c), PQ_FILE)); }
    /** It is not there, for sure. A folder that cannot be listed, or something else under its name, is no answer: it throws. */
    private static boolean absent(File file) throws java.io.IOException {
        if (Files.isRegularFile(file.toPath())) return false;
        String[] all = file.getParentFile().list();
        if (all == null || Arrays.asList(all).contains(file.getName()) || !Files.notExists(file.toPath())) throw new java.io.IOException();
        return true;
    }
    /** The names in a folder are on the medium, and the folder's own in the one above it: a cut of the power takes none of them back. */
    private static void settled(File folder) throws java.io.IOException {
        for (File f : new File[] {folder, folder.getParentFile()}) try (FileChannel at = FileChannel.open(f.toPath(), StandardOpenOption.READ)) { at.force(true); }
    }

    /** A stream whose buffer is wiped by reset, and never grows. */
    private static final class Wiped extends ByteArrayOutputStream {
        Wiped(int most) { super(most); }
        @Override public synchronized void reset() { Arrays.fill(buf, (byte) 0); super.reset(); }
    }

    /** One of this app's keys is there. A keystore that throws: not known to be. */
    static boolean any() { try { return store().aliases().hasMoreElements(); } catch (Exception e) { return false; } }

    static byte[] sign(byte[] message) throws Exception {
        Signature s = Signature.getInstance("SHA256withECDSA");
        s.initSign((PrivateKey) store().getKey(IDENTITY, null));
        s.update(message);
        return s.sign();
    }

    /** The quick key's point, made if there is none, and the slot key with it; nothing where that cannot be. Beside a vault none is made in the place of one that went while
     * the app ran: the next start would take it for the one it knows, and say nothing of a vault that no longer opens. The released app's quick key finds no slot, and it
     * makes that one again itself. */
    static byte[] quietly(Context c) {
        boolean vault = slotted(Place.files(c));
        quietly(SLOT, !vault);
        noted(c);
        return quietly(QUICK, !vault || Place.released(c));
    }
    private static boolean slotted(File root) {
        for (String at : new String[] {"slots", "homes/0/slots", "homes/1/slots"}) {
            File folder = new File(root, at);
            String[] all = folder.list();
            // One that is there and cannot be looked into may hold a vault.
            if (all == null ? folder.exists() : all.length != 0) return true;
        }
        return false;
    }
    /** That this phone has a slot key, for {@link #begin}. A full disk: at the next start. */
    private static synchronized void noted(Context c) {
        File file = new File(Place.files(c), SLOT_FILE);
        try { if (!Place.released(c) && !file.isFile() && store().getCertificate(SLOT) != null) { Files.write(file.toPath(), new byte[0]); settled(file.getParentFile()); } } catch (Exception e) { }
    }
    private static synchronized byte[] quietly(String alias, boolean makes) {
        try {
            KeyStore ks = store();
            Certificate had = ks.getCertificate(alias);
            return had != null ? x963(had.getPublicKey()) : makes ? x963(make(alias)) : new byte[0];
        } catch (Exception e) { return new byte[0]; }
    }

    /** The 32 bytes that the quick key, or the `slot` key, shares with `peer`; none, if the key is gone for good (the phone's lock was removed): {@link #quietly}. One byte: the person has not proven who they are, or it was too long ago. Throws: refused. */
    static synchronized byte[] agree(byte[] peer, boolean slot) throws Exception {
        String alias = slot ? SLOT : QUICK;
        KeyStore ks = store();
        Key key = ks.getKey(alias, null);
        // Android has deleted it already.
        if (key == null) return new byte[0];
        try {
            KeyAgreement a = KeyAgreement.getInstance("ECDH", STORE);
            a.init(key);
            a.doPhase(point(peer), true);
            return a.generateSecret();
        } catch (UserNotAuthenticatedException e) {
            return new byte[1];
        } catch (KeyPermanentlyInvalidatedException e) {
            ks.deleteEntry(alias);
            return new byte[0];
        }
    }

    private interface Maker<T> { T with(boolean strongBox) throws Exception; }
    private static <T> T strongBoxOrTee(Maker<T> m) throws Exception { try { return m.with(true); } catch (Exception e) { return m.with(false); } }

    private static PublicKey make(String alias) throws Exception {
        boolean agrees = alias.equals(QUICK) || alias.equals(SLOT);
        Maker<PublicKey> m = strongBox -> {
            KeyGenParameterSpec.Builder b = new KeyGenParameterSpec.Builder(alias, agrees ? KeyProperties.PURPOSE_AGREE_KEY : KeyProperties.PURPOSE_SIGN)
                    .setAlgorithmParameterSpec(new ECGenParameterSpec("secp256r1")).setIsStrongBoxBacked(strongBox);
            if (agrees) b.setUserAuthenticationRequired(true).setUserAuthenticationParameters(WINDOW_S, KeyProperties.AUTH_BIOMETRIC_STRONG | KeyProperties.AUTH_DEVICE_CREDENTIAL);
            else b.setDigests(KeyProperties.DIGEST_SHA256);
            KeyPairGenerator g = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, STORE);
            g.initialize(b.build());
            return g.generateKeyPair().getPublic();
        };
        // The quick key in the TEE: ten times as fast, and a rebuild of hundreds of sites ends within the window.
        return alias.equals(QUICK) ? m.with(false) : strongBoxOrTee(m);
    }

    /** The ML-DSA seed: 12 bytes of IV, then the ciphertext and its tag. A file that is there and does not open is an error, never a new key. */
    private static byte[] opened(KeyStore ks, File file) throws Exception {
        byte[] sealed = Files.readAllBytes(file.toPath());
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.DECRYPT_MODE, ks.getKey(IDENTITY_PQ, null), new GCMParameterSpec(128, sealed, 0, 12));
        byte[] seed = c.doFinal(sealed, 12, sealed.length - 12);
        if (seed.length != 32) throw new IllegalStateException();
        return seed;
    }

    /** Only where no seed file is stored. Before the seed is used the file is on the medium, and it was read back and opened by its key. */
    private static byte[] made(KeyStore ks, File file, byte[] fresh) throws Exception {
        if (fresh.length != 32) throw new IllegalArgumentException();
        ks.deleteEntry(IDENTITY_PQ);
        SecretKey key = strongBoxOrTee(strongBox -> {
            KeyGenerator g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, STORE);
            g.init(new KeyGenParameterSpec.Builder(IDENTITY_PQ, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT).setKeySize(256)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).setIsStrongBoxBacked(strongBox).build());
            return g.generateKey();
        });
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.ENCRYPT_MODE, key);
        byte[] iv = c.getIV(), body = c.doFinal(fresh), sealed = Arrays.copyOf(iv, iv.length + body.length);
        System.arraycopy(body, 0, sealed, iv.length, body.length);
        File part = new File(file.getPath() + ".tmp");
        try (FileOutputStream out = new FileOutputStream(part)) { out.write(sealed); out.getFD().sync(); }
        if (!part.renameTo(file)) { part.delete(); throw new java.io.IOException(); }
        settled(file.getParentFile());
        byte[] back = opened(ks, file);
        if (!java.security.MessageDigest.isEqual(back, fresh)) { Arrays.fill(back, (byte) 0); throw new IllegalStateException(); }
        return back;
    }

    /**
     * The network's identity (a node's private key and a pre-shared key), which core/net_identity.blood keeps: sealed by an AES key of the keystore that asks
     * nobody, since the network runs before anyone opens the vault. The file: 12 bytes of IV, then the ciphertext and its tag. New here: the released app has
     * no such key or file. Nothing: there is none, or its key is gone and it can never be opened. Throws: it could not be read now.
     */
    static synchronized byte[] network(Context c, boolean iroh) throws Exception {
        File file = new File(c.getNoBackupFilesDir(), iroh ? IROH_FILE : NETWORK_FILE);
        if (!file.isFile()) return new byte[0];
        Key key = store().getKey(iroh ? IROH : NETWORK, null);
        if (key == null) return new byte[0];
        byte[] sealed = Files.readAllBytes(file.toPath());
        Cipher open = Cipher.getInstance("AES/GCM/NoPadding");
        open.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(128, sealed, 0, 12));
        return open.doFinal(sealed, 12, sealed.length - 12);
    }

    /** Over what is there; one that fails leaves the old one. In the TEE, not a StrongBox: it is read as the app starts. The keystore draws each IV itself. */
    static synchronized void network(Context c, boolean iroh, byte[] plain) throws Exception {
        String alias = iroh ? IROH : NETWORK;
        Key key = store().getKey(alias, null);
        if (key == null) {
            KeyGenerator g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, STORE);
            g.init(new KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT).setKeySize(256)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
            key = g.generateKey();
        }
        Cipher seal = Cipher.getInstance("AES/GCM/NoPadding");
        seal.init(Cipher.ENCRYPT_MODE, key);
        byte[] iv = seal.getIV(), body = seal.doFinal(plain);
        if (iv.length != 12) throw new IllegalStateException();
        File file = new File(c.getNoBackupFilesDir(), iroh ? IROH_FILE : NETWORK_FILE), part = new File(file.getPath() + ".tmp");
        try (FileOutputStream out = new FileOutputStream(part)) { out.write(iv); out.write(body); out.getFD().sync(); }
        if (!part.renameTo(file)) { part.delete(); throw new java.io.IOException(); }
    }

    private static boolean software(KeyStore ks) throws Exception {
        for (String alias : new String[] {IDENTITY, IDENTITY_PQ, SLOT, QUICK}) {
            Key k = ks.getKey(alias, null);
            if (k == null) continue;
            KeyInfo i = k instanceof SecretKey s ? (KeyInfo) SecretKeyFactory.getInstance(k.getAlgorithm(), STORE).getKeySpec(s, KeyInfo.class)
                    : KeyFactory.getInstance(k.getAlgorithm(), STORE).getKeySpec(k, KeyInfo.class);
            int level = i.getSecurityLevel();
            if (level != KeyProperties.SECURITY_LEVEL_STRONGBOX && level != KeyProperties.SECURITY_LEVEL_TRUSTED_ENVIRONMENT) return true;
        }
        return false;
    }

    private static byte[] x963(PublicKey key) {
        ECPoint w = ((ECPublicKey) key).getW();
        byte[] out = new byte[65];
        out[0] = 4;
        put(w.getAffineX(), out, 1);
        put(w.getAffineY(), out, 33);
        return out;
    }
    private static void put(BigInteger n, byte[] out, int at) {
        byte[] raw = n.toByteArray();
        int take = Math.min(raw.length, 32);
        System.arraycopy(raw, raw.length - take, out, at + 32 - take, take);
    }
    private static PublicKey point(byte[] b) throws Exception {
        if (b.length != 65 || b[0] != 4) throw new IllegalArgumentException();
        AlgorithmParameters p = AlgorithmParameters.getInstance("EC");
        p.init(new ECGenParameterSpec("secp256r1"));
        ECPoint w = new ECPoint(new BigInteger(1, Arrays.copyOfRange(b, 1, 33)), new BigInteger(1, Arrays.copyOfRange(b, 33, 65)));
        return KeyFactory.getInstance("EC").generatePublic(new ECPublicKeySpec(w, p.getParameterSpec(ECParameterSpec.class)));
    }
}
