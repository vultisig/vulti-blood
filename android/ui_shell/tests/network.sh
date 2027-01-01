#!/bin/sh
# network.sh      Where Android keeps the network's identity: DeviceKeys.java's `network`, as it is, on JDK 17 with a keystore made up here (the JDK's own
# AES-GCM). Not a phone's keystore: that one is to be seen on a phone.
set -eu
here=$(cd "$(dirname "$0")" && pwd) d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
a=$d/android/security/keystore; mkdir -p "$a" "$d/android/content" "$d/com/vulti/blood"
cp "$here/../java/com/vulti/blood/DeviceKeys.java" "$d/com/vulti/blood/"
# The network's files lie beside the store, whoever's place the app has.
printf 'package com.vulti.blood; class Place { static boolean released(android.content.Context c) { return false; } static java.io.File files(android.content.Context c) { throw new AssertionError(); } }' > "$d/com/vulti/blood/Place.java"
printf 'package android.content; public class Context { public java.io.File dir; public java.io.File getNoBackupFilesDir() { return dir; } }' > "$d/android/content/Context.java"
printf 'package android.security.keystore; public class KeyInfo implements java.security.spec.KeySpec { public int getSecurityLevel() { return 1; } }' > "$a/KeyInfo.java"
for e in KeyPermanentlyInvalidatedException UserNotAuthenticatedException; do printf 'package android.security.keystore; public class %s extends java.security.InvalidKeyException {}' $e > "$a/$e.java"; done
cat > "$a/KeyProperties.java" <<'J'
package android.security.keystore;
public class KeyProperties {
    public static final int PURPOSE_ENCRYPT = 1, PURPOSE_DECRYPT = 2, PURPOSE_SIGN = 4, PURPOSE_AGREE_KEY = 64, AUTH_BIOMETRIC_STRONG = 15, AUTH_DEVICE_CREDENTIAL = 32768, SECURITY_LEVEL_STRONGBOX = 2, SECURITY_LEVEL_TRUSTED_ENVIRONMENT = 1;
    public static final String DIGEST_SHA256 = "SHA-256", KEY_ALGORITHM_EC = "EC", KEY_ALGORITHM_AES = "AES", BLOCK_MODE_GCM = "GCM", ENCRYPTION_PADDING_NONE = "NoPadding";
}
J
cat > "$a/KeyGenParameterSpec.java" <<'J'
package android.security.keystore;
public class KeyGenParameterSpec implements java.security.spec.AlgorithmParameterSpec {
    public String alias; public int purposes, bits; public boolean asks, strong; public String modes = "", pads = "";
    public static class Builder {
        KeyGenParameterSpec s = new KeyGenParameterSpec();
        public Builder(String alias, int purposes) { s.alias = alias; s.purposes = purposes; }
        public Builder setAlgorithmParameterSpec(java.security.spec.AlgorithmParameterSpec p) { return this; }
        public Builder setIsStrongBoxBacked(boolean b) { s.strong = b; return this; }
        public Builder setUserAuthenticationRequired(boolean b) { s.asks = b; return this; }
        public Builder setUserAuthenticationParameters(int a, int b) { return this; }
        public Builder setDigests(String... d) { return this; }
        public Builder setKeySize(int n) { s.bits = n; return this; }
        public Builder setBlockModes(String... m) { s.modes = String.join(",", m); return this; }
        public Builder setEncryptionPaddings(String... p) { s.pads = String.join(",", p); return this; }
        public KeyGenParameterSpec build() { return s; }
    }
}
J
cat > "$d/com/vulti/blood/T.java" <<'J'
package com.vulti.blood;
import java.io.*; import java.nio.file.Files; import java.security.*; import java.util.*; import javax.crypto.*; import javax.crypto.spec.SecretKeySpec;
import android.security.keystore.KeyGenParameterSpec;
public class T {
    static final Map<String, Key> keys = new HashMap<>(); static KeyGenParameterSpec made; static int makes; static boolean silent;
    public static class Store extends KeyStoreSpi {
        public Key engineGetKey(String a, char[] p) throws UnrecoverableKeyException { if (silent) throw new UnrecoverableKeyException(); return keys.get(a); }
        public void engineLoad(InputStream i, char[] p) {} public void engineStore(OutputStream o, char[] p) {}
        public java.security.cert.Certificate[] engineGetCertificateChain(String a) { return null; } public java.security.cert.Certificate engineGetCertificate(String a) { return null; }
        public Date engineGetCreationDate(String a) { return null; } public void engineDeleteEntry(String a) { keys.remove(a); }
        public void engineSetKeyEntry(String a, Key k, char[] p, java.security.cert.Certificate[] c) {} public void engineSetKeyEntry(String a, byte[] k, java.security.cert.Certificate[] c) {} public void engineSetCertificateEntry(String a, java.security.cert.Certificate c) {}
        public Enumeration<String> engineAliases() { return Collections.enumeration(keys.keySet()); } public boolean engineContainsAlias(String a) { return keys.containsKey(a); } public int engineSize() { return keys.size(); }
        public boolean engineIsKeyEntry(String a) { return true; } public boolean engineIsCertificateEntry(String a) { return false; } public String engineGetCertificateAlias(java.security.cert.Certificate c) { return null; }
    }
    public static class Gen extends KeyGeneratorSpi {
        protected void engineInit(SecureRandom r) {} protected void engineInit(int n, SecureRandom r) {} protected void engineInit(java.security.spec.AlgorithmParameterSpec p, SecureRandom r) { made = (KeyGenParameterSpec) p; }
        protected SecretKey engineGenerateKey() { byte[] b = new byte[made.bits / 8]; new SecureRandom().nextBytes(b); makes++; SecretKey k = new SecretKeySpec(b, "AES"); keys.put(made.alias, k); return k; }
    }
    static void ok(boolean b, String what) { if (!b) throw new AssertionError(what); System.out.println("PASS " + what); }
    interface Does { void it() throws Exception; }
    static boolean throwsIt(Does f) { try { f.it(); return false; } catch (Exception e) { return true; } }
    public static void main(String[] args) throws Exception {
        Security.addProvider(new Provider("AndroidKeyStore", "1", "") {{ put("KeyStore.AndroidKeyStore", Store.class.getName()); put("KeyGenerator.AES", Gen.class.getName()); }});
        android.content.Context c = new android.content.Context(); c.dir = new File(args[0]); File f = new File(c.dir, "network.bin");
        byte[] one = "{\"private_key\":\"privkey:made-up-1\"}".getBytes(), two = "{\"private_key\":\"privkey:made-up-2\"}".getBytes();
        ok(DeviceKeys.network(c, false).length == 0 && makes == 0, "nothing kept: nothing, and no key is made to look");
        DeviceKeys.network(c, false, one);
        ok(Arrays.equals(DeviceKeys.network(c, false), one), "what is kept comes back");
        ok(made.alias.equals("vulti-network") && made.bits == 256 && made.modes.equals("GCM") && made.pads.equals("NoPadding") && !made.asks && !made.strong, "its key: AES-256-GCM of its own, that asks nobody");
        byte[] a = Files.readAllBytes(f.toPath());
        ok(a.length == 12 + one.length + 16 && !new String(a, "ISO-8859-1").contains("made-up"), "the file has nothing of it in the open");
        DeviceKeys.network(c, false, one); byte[] b = Files.readAllBytes(f.toPath());
        ok(makes == 1 && !Arrays.equals(Arrays.copyOf(a, 12), Arrays.copyOf(b, 12)), "the same key again, and another IV");
        DeviceKeys.network(c, false, two);
        ok(Arrays.equals(DeviceKeys.network(c, false), two) && c.dir.list().length == 1, "a new one takes the old one's place, and nothing else is left");
        silent = true;
        ok(throwsIt(() -> DeviceKeys.network(c, false)) && throwsIt(() -> DeviceKeys.network(c, false, one)), "a keystore that does not answer: an error, not \"none\"");
        silent = false;
        ok(Arrays.equals(DeviceKeys.network(c, false), two), "and what was there is still there");
        b = Files.readAllBytes(f.toPath()); b[20] ^= 1; Files.write(f.toPath(), b);
        ok(throwsIt(() -> DeviceKeys.network(c, false)), "a changed file does not open");
        keys.clear();
        ok(DeviceKeys.network(c, false).length == 0, "its key is gone for good: there is none");
        DeviceKeys.network(c, false, one);
        ok(makes == 2 && Arrays.equals(DeviceKeys.network(c, false), one), "and the next one is kept");
        ok(DeviceKeys.network(c, true).length == 0, "iroh's is another: there is none yet");
        DeviceKeys.network(c, true, two);
        ok(makes == 3 && made.alias.equals("vulti-network-iroh") && made.bits == 256 && !made.asks, "it has a key of its own, of the same kind");
        ok(Arrays.equals(DeviceKeys.network(c, true), two) && Arrays.equals(DeviceKeys.network(c, false), one) && c.dir.list().length == 2, "and both come back");
    }
}
J
mkdir "$d/out" "$d/kept"
javac -nowarn -d "$d/out" $(find "$d" -name '*.java') && java -ea -cp "$d/out" com.vulti.blood.T "$d/kept"
