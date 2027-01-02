#!/bin/sh
# keys.sh         Over a vault no key of the device is made, and what is missing is named: DeviceKeys.java's `begin`, as it is, on JDK 17 with a keystore
# made up here. Not a phone's keystore: that one is to be seen on a phone.
set -eu
here=$(cd "$(dirname "$0")" && pwd) d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
a=$d/android/security/keystore; mkdir -p "$a" "$d/android/content" "$d/com/vulti/blood"
cp "$here/../java/com/vulti/blood/DeviceKeys.java" "$d/com/vulti/blood/"
cp "$here/../java/com/vulti/blood/Place.java" "$d/com/vulti/blood/"; mkdir -p "$d/android/content/pm" "$d/android/os"
printf 'package android.os; public class Bundle { public String said; public String getString(String k) { return k.equals("com.vulti.blood.released") ? said : null; } }' > "$d/android/os/Bundle.java"
printf 'package android.content.pm; public class ApplicationInfo { public android.os.Bundle metaData; }' > "$d/android/content/pm/ApplicationInfo.java"
printf 'package android.content.pm; public class PackageManager { public static final int GET_META_DATA = 128; public static class NameNotFoundException extends Exception {} public static String said; public ApplicationInfo getApplicationInfo(String p, int f) throws NameNotFoundException { ApplicationInfo i = new ApplicationInfo(); i.metaData = new android.os.Bundle(); i.metaData.said = said; return i; } }' > "$d/android/content/pm/PackageManager.java"
printf 'package android.content; public class Context { public java.io.File dir; public java.io.File getNoBackupFilesDir() { return dir; } public String getPackageName() { return "x"; } public android.content.pm.PackageManager getPackageManager() { return new android.content.pm.PackageManager(); } }' > "$d/android/content/Context.java"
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
    public String alias; public int purposes, bits, seconds, by; public boolean asks, strong; public String modes = "", pads = "";
    public static class Builder {
        KeyGenParameterSpec s = new KeyGenParameterSpec();
        public Builder(String alias, int purposes) { s.alias = alias; s.purposes = purposes; }
        public Builder setAlgorithmParameterSpec(java.security.spec.AlgorithmParameterSpec p) { return this; }
        public Builder setIsStrongBoxBacked(boolean b) { s.strong = b; return this; }
        public Builder setUserAuthenticationRequired(boolean b) { s.asks = b; return this; }
        public Builder setUserAuthenticationParameters(int a, int b) { s.seconds = a; s.by = b; return this; }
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
    static final Set<String> has = new TreeSet<>(); static int makes; static boolean silent;
    static final KeyPair pair; static { try { KeyPairGenerator g = KeyPairGenerator.getInstance("EC"); g.initialize(256); pair = g.generateKeyPair(); } catch (Exception e) { throw new Error(e); } }
    static final SecretKey wrap = new SecretKeySpec(new byte[32], "AES");
    static class Cert extends java.security.cert.Certificate {
        Cert() { super("made up"); } public byte[] getEncoded() { return new byte[0]; } public void verify(PublicKey k) {} public void verify(PublicKey k, String p) {}
        public String toString() { return ""; } public PublicKey getPublicKey() { return pair.getPublic(); }
    }
    public static class Store extends KeyStoreSpi {
        public Key engineGetKey(String a, char[] p) throws UnrecoverableKeyException { if (silent) throw new UnrecoverableKeyException(); return !has.contains(a) ? null : a.endsWith("pq") ? wrap : pair.getPrivate(); }
        public void engineLoad(InputStream i, char[] p) throws IOException { if (silent) throw new IOException(); } public void engineStore(OutputStream o, char[] p) {}
        public java.security.cert.Certificate engineGetCertificate(String a) { return has.contains(a) ? new Cert() : null; }
        public java.security.cert.Certificate[] engineGetCertificateChain(String a) { return new java.security.cert.Certificate[] {new Cert()}; }
        public KeyStore.Entry engineGetEntry(String a, KeyStore.ProtectionParameter p) { return !has.contains(a) ? null : a.endsWith("pq") ? new KeyStore.SecretKeyEntry(wrap) : new KeyStore.PrivateKeyEntry(pair.getPrivate(), engineGetCertificateChain(a)); }
        public boolean engineEntryInstanceOf(String a, Class<? extends KeyStore.Entry> c) { return c.isInstance(engineGetEntry(a, null)); }
        public Date engineGetCreationDate(String a) { return null; } public void engineDeleteEntry(String a) { has.remove(a); }
        public void engineSetKeyEntry(String a, Key k, char[] p, java.security.cert.Certificate[] c) {} public void engineSetKeyEntry(String a, byte[] k, java.security.cert.Certificate[] c) {} public void engineSetCertificateEntry(String a, java.security.cert.Certificate c) {}
        public Enumeration<String> engineAliases() { return Collections.enumeration(has); } public boolean engineContainsAlias(String a) { return has.contains(a); } public int engineSize() { return has.size(); }
        public boolean engineIsKeyEntry(String a) { return true; } public boolean engineIsCertificateEntry(String a) { return false; } public String engineGetCertificateAlias(java.security.cert.Certificate c) { return null; }
    }
    /** How each key was made. `chip`: the phone has a StrongBox. */
    static final Map<String, KeyGenParameterSpec> how = new TreeMap<>(); static boolean chip = true;
    static void made(java.security.spec.AlgorithmParameterSpec p) { KeyGenParameterSpec s = (KeyGenParameterSpec) p; if (s.strong && !chip) throw new ProviderException("no StrongBox"); how.put(s.alias, s); has.add(s.alias); makes++; }
    /** As `DeviceKey` in the released app's Keys.kt makes its two. */
    static boolean asKotlin(String alias, boolean strong) { KeyGenParameterSpec s = how.get(alias); return s != null && s.purposes == 64 && s.asks && s.seconds == 15 && s.by == (15 | 32768) && s.strong == strong; }
    public static class Gen extends KeyGeneratorSpi {
        java.security.spec.AlgorithmParameterSpec p;
        protected void engineInit(SecureRandom r) {} protected void engineInit(int n, SecureRandom r) {} protected void engineInit(java.security.spec.AlgorithmParameterSpec p, SecureRandom r) { this.p = p; }
        protected SecretKey engineGenerateKey() { made(p); return wrap; }
    }
    public static class Pairs extends KeyPairGeneratorSpi {
        java.security.spec.AlgorithmParameterSpec p;
        public void initialize(int n, SecureRandom r) {} public void initialize(java.security.spec.AlgorithmParameterSpec p, SecureRandom r) { this.p = p; }
        public KeyPair generateKeyPair() { made(p); return pair; }
    }
    public static class Info extends KeyFactorySpi {
        protected PublicKey engineGeneratePublic(java.security.spec.KeySpec k) { return null; } protected PrivateKey engineGeneratePrivate(java.security.spec.KeySpec k) { return null; } protected Key engineTranslateKey(Key k) { return k; }
        protected <T extends java.security.spec.KeySpec> T engineGetKeySpec(Key k, Class<T> c) { return c.cast(new android.security.keystore.KeyInfo()); }
    }
    public static class Wraps extends SecretKeyFactorySpi {
        protected SecretKey engineGenerateSecret(java.security.spec.KeySpec k) { return wrap; } protected java.security.spec.KeySpec engineGetKeySpec(SecretKey k, Class<?> c) { return new android.security.keystore.KeyInfo(); } protected SecretKey engineTranslateKey(SecretKey k) { return k; }
    }
    /** As the manifest says it from here on. */
    static void place(String said) { android.content.pm.PackageManager.said = said; Place.released = null; }
    static void ok(boolean b, String what) { if (!b) throw new AssertionError(what); System.out.println("PASS " + what); }
    static String lost(byte[] b) { return b[0] == DeviceKeys.LOST ? new String(b, 1, b.length - 1) : "ready"; }
    public static void main(String[] args) throws Exception {
        Security.addProvider(new Provider("AndroidKeyStore", "1", "") {{ put("KeyStore.AndroidKeyStore", Store.class.getName()); put("KeyGenerator.AES", Gen.class.getName()); put("KeyPairGenerator.EC", Pairs.class.getName()); put("SecretKeyFactory.AES", Wraps.class.getName()); put("KeyFactory.EC", Info.class.getName()); }});
        android.content.Context c = new android.content.Context(); c.dir = new File(args[0]); byte[] fresh = new byte[32];
        ok(!DeviceKeys.any(), "no key of ours: none is said to be there");
        ok(lost(DeviceKeys.begin(c, true, fresh)).equals("vulti-identity\nidentity-pq.bin\nquick key\n") && makes == 0 && c.dir.list().length == 0, "a vault and no key at all: all three are named, and nothing is made");
        ok(DeviceKeys.begin(c, false, fresh)[0] == DeviceKeys.READY && has.contains("vulti-quick-tee") && DeviceKeys.any(), "no vault: they are made");
        int n = makes;
        ok(DeviceKeys.begin(c, true, fresh)[0] == DeviceKeys.READY && makes == n, "a vault and its keys: they are found");
        has.remove("vulti-quick-tee");
        ok(lost(DeviceKeys.begin(c, true, fresh)).equals("quick key\n") && makes == n && !has.contains("vulti-quick-tee"), "the phone's lock was taken away, and the quick key with it: it is named, and no other is made");
        // The slot key: a vault's slot is found by it.
        ok(asKotlin("vulti-quick", true) && asKotlin("vulti-quick-tee", false), "the slot key is the StrongBox's, the quick key is not, and both ask for the person");
        has.add("vulti-quick-tee"); has.remove("vulti-quick");
        ok(lost(DeviceKeys.begin(c, true, fresh)).equals("quick key\n") && makes == n, "a slot key that was here is gone: it is named, and no other is made");
        new File(c.dir, "slot-key").delete(); chip = false;
        ok(DeviceKeys.begin(c, true, fresh)[0] == DeviceKeys.READY && makes == n + 1 && asKotlin("vulti-quick", false) && new File(c.dir, "slot-key").isFile(), "a vault of an earlier build, which had none: it is made, by the TEE where there is no StrongBox");
        chip = true; n = makes;
        new File(c.dir, "slot-key").delete(); has.remove("vulti-quick"); DeviceKeys.quietly(c);
        ok(makes == ++n && new File(c.dir, "slot-key").isFile(), "a phone that got its lock while the app ran: the slot key is made then, and noted then");
        // The phone's lock was taken away and set again while the app runs: both keys are gone for good, and another beside the vault would be taken for them at the next start.
        File slots = new File(c.dir, "slots"); slots.mkdir();
        for (String gone : new String[] {"vulti-quick", "vulti-quick-tee"}) {
            new File(slots, "a").createNewFile(); has.add("vulti-quick"); has.add("vulti-quick-tee"); has.remove(gone); DeviceKeys.quietly(c);
            ok(makes == n && !has.contains(gone) && lost(DeviceKeys.begin(c, true, fresh)).equals("quick key\n"), gone + " went while the app ran: none is made beside the vault, and the next start names it");
            new File(slots, "a").delete(); DeviceKeys.quietly(c);
            ok(makes == ++n && has.contains(gone), "without a vault it is made, as on a phone that got its lock just now");
        }
        slots.delete(); slots.createNewFile(); has.remove("vulti-quick"); DeviceKeys.quietly(c); ok(makes == n && !has.contains("vulti-quick"), "a folder that cannot be looked into may hold a vault"); slots.delete(); has.add("vulti-quick");
        new File(c.dir, "slot-key").delete(); new File(c.dir, "slot-key").mkdir(); ok(DeviceKeys.begin(c, true, fresh)[0] == DeviceKeys.READY, "the note cannot be written: the app begins all the same");
        // The folder is empty and the keys are there, on a phone whose app was never updated: whatever took the files, no key goes after them (a red of 2 January 2027).
        // own_keys.blood asks `orphaned` before it says that there is no vault, and then begins as where one is.
        File kept = c.dir; Set<String> before = new TreeSet<>(has), held; Files.copy(new File(kept, "identity-pq.bin").toPath(), new File(kept, "empty.bin").toPath()); c.dir = new File(kept, "empty"); c.dir.mkdir(); n = makes;
        ok(DeviceKeys.orphaned(c) && lost(DeviceKeys.begin(c, true, fresh)).equals("identity-pq.bin\n") && makes == n && has.equals(before) && c.dir.list().length == 0, "an empty folder beside the keys: it is said, the file is named, and no key is made or deleted");
        ok(DeviceKeys.begin(c, false, fresh)[0] == DeviceKeys.READY && makes == n + 1 && has.equals(before) && new File(c.dir, "identity-pq.bin").length() == 60 && !DeviceKeys.orphaned(c), "the same, and the person begins anew: the seed's key and its file are made, the others stay");
        ok(DeviceKeys.begin(c, false, fresh)[0] == DeviceKeys.READY && makes == n + 1, "and the next start finds them");
        // What is no answer is none: nothing is made and nothing goes.
        new File(c.dir, "identity-pq.bin").delete(); new File(c.dir, "identity-pq.bin").mkdir(); n = makes;
        for (int i = 0; i < 2; i++) {
            int threwAll = 0;
            try { DeviceKeys.orphaned(c); } catch (Exception e) { threwAll++; } try { DeviceKeys.begin(c, false, fresh); } catch (Exception e) { threwAll++; } try { DeviceKeys.begin(c, true, fresh); } catch (Exception e) { threwAll++; }
            ok(threwAll == 3 && makes == n && has.equals(before), (i == 0 ? "the file cannot be read" : "the folder cannot be looked into") + ": an error, and no key is made or deleted");
            c.dir = new File(kept, "no folder"); if (i == 0) c.dir.createNewFile();
        }
        // A first start that was cut behind each of its steps: the next one makes the rest or finds it, and never says that something is lost.
        String[] steps = {"the key was deleted", "the seed's key was made", "the file was begun", "the file has its name", "the identity was made", "the quick key was made"};
        for (int i = 0; i < steps.length; i++) {
            c.dir = new File(kept, "cut" + i); c.dir.mkdir(); has.clear(); n = makes;
            if (i >= 1) has.add("vulti-identity-pq"); if (i == 2) Files.write(new File(c.dir, "identity-pq.bin.tmp").toPath(), new byte[7]); if (i >= 3) Files.copy(new File(kept, "empty.bin").toPath(), new File(c.dir, "identity-pq.bin").toPath());
            if (i >= 4) has.add("vulti-identity"); if (i >= 5) has.add("vulti-quick-tee");
            ok(!DeviceKeys.orphaned(c) && DeviceKeys.begin(c, false, fresh)[0] == DeviceKeys.READY && makes - n == new int[] {4, 4, 4, 3, 2, 1}[i] && has.equals(before), "a first start cut after " + steps[i] + ": the next one ends it");
        }
        // A new phone; one whose data the person cleared, which takes the keys too; and one where a sheet over another app came before the app.
        for (boolean sheet : new boolean[] {false, true}) {
            c.dir = new File(kept, "new" + sheet); c.dir.mkdir(); has.clear(); n = makes; if (sheet) DeviceKeys.quietly(c);
            ok(!DeviceKeys.orphaned(c) && DeviceKeys.begin(c, false, fresh)[0] == DeviceKeys.READY && makes == n + 4 && has.equals(before), sheet ? "a new phone where a sheet over another app came first: the rest is made" : "a new phone, or one whose data was cleared: all are made");
        }
        // As the released app leaves a phone, with a vault and without.
        place("yes"); c.dir = new File(kept, "released"); c.dir.mkdir(); Files.copy(new File(kept, "empty.bin").toPath(), new File(Place.files(c), "identity-pq.bin").toPath()); n = makes;
        ok(!DeviceKeys.orphaned(c) && DeviceKeys.begin(c, true, fresh)[0] == DeviceKeys.READY && DeviceKeys.begin(c, false, fresh)[0] == DeviceKeys.READY && makes == n && has.equals(before), "as the released app left it, with a vault or without: its keys are found, and nothing is made");
        new File(Place.files(c), "identity-pq.bin").delete(); ok(DeviceKeys.orphaned(c), "its folder empty: it is said");
        place(null); c.dir = kept; has.clear(); has.addAll(before); n = makes;
        // In the released app's place.
        place("yes");
        File own = new File(c.dir, "vulti"); ok(!own.exists() && Place.files(c).equals(own) && own.isDirectory(), "the released app's folder, made where there is none yet");
        Files.copy(new File(c.dir, "identity-pq.bin").toPath(), new File(own, "identity-pq.bin").toPath());
        new File(c.dir, "slot-key").delete(); has.remove("vulti-quick");
        ok(lost(DeviceKeys.begin(c, true, fresh)).equals("quick key\n") && makes == n, "the released app's vault without its slot key: it is named, and nothing is made");
        has.add("vulti-quick"); has.remove("vulti-quick-tee");
        byte[] b = DeviceKeys.begin(c, true, fresh);
        ok(b[0] == DeviceKeys.READY && (b[1] & 2) != 0 && makes == n + 1 && asKotlin("vulti-quick-tee", false) && own.list().length == 1 && !new File(c.dir, "slot-key").exists(), "the released app's vault without a quick key: it is made, as there, and nothing else is written");
        n = makes; File home = new File(own, "homes/1/slots"); home.mkdirs(); new File(home, "a").createNewFile(); has.remove("vulti-quick"); has.remove("vulti-quick-tee"); DeviceKeys.quietly(c);
        ok(makes == n + 1 && !has.contains("vulti-quick") && has.contains("vulti-quick-tee"), "the released app's vault, in either home, and both keys gone: the quick key alone is made again, as there");
        place(null); n = makes; has.add("vulti-quick");
        has.remove("vulti-quick"); has.remove("vulti-quick-tee"); byte[] peer = new byte[65]; peer[0] = 4;
        boolean gone = true; try { for (boolean slot : new boolean[] {true, false, true}) gone &= DeviceKeys.agree(peer, slot).length == 0; } catch (Exception e) { gone = false; }
        ok(gone && makes == n, "a key that Android has deleted with the phone's lock: gone, each time it is wanted, and not refused");
        has.add("vulti-quick"); has.add("vulti-quick-tee");
        silent = true;
        boolean threw = false; try { DeviceKeys.begin(c, true, fresh); } catch (Exception e) { threw = true; }
        ok(threw && makes == n && !DeviceKeys.any(), "a keystore that does not answer: an error, never a missing key");
    }
}
J
# On the medium before it counts, which no test here can cut: the seed's file before its name, its name before the seed is used, and read back; and the slot key's note with its name.
flat=$(tr -s ' \n' ' ' < "$d/com/vulti/blood/DeviceKeys.java")
case $flat in *'out.write(sealed); out.getFD().sync(); } if (!part.renameTo(file)) { part.delete(); throw new java.io.IOException(); } settled(file.getParentFile()); byte[] back = opened(ks, file);'*) ;; *) echo "keys.sh: the seed's file is not on the medium before the seed is used" >&2; exit 1 ;; esac
case $flat in *'Files.write(file.toPath(), new byte[0]); settled(file.getParentFile());'*) ;; *) echo "keys.sh: the slot key's note is not on the medium" >&2; exit 1 ;; esac
mkdir "$d/out" "$d/kept"
javac -nowarn -d "$d/out" $(find "$d" -name '*.java') && java -ea -cp "$d/out" com.vulti.blood.T "$d/kept"
# The stand-in for TEST_KEYS=1 has every function that the app calls of the real one, as it is: that build had not compiled for a while and nobody saw it.
mkdir "$d/test" "$d/testout"; cp "$here/../emulator/keys/DeviceKeys.java" "$d/test/"; javac -nowarn -cp "$d/out" -d "$d/testout" "$d/test/DeviceKeys.java"
says() { javap -p -cp "$1" com.vulti.blood.DeviceKeys | sed -n 's/^ *\(.*static .*(.*)\).*/\1/p' | grep -v private | sed 's/synchronized //; s/^ *//' | sort; }
says "$d/testout" > "$d/stand-in"; called=$(grep -rhoE 'DeviceKeys\.[a-zA-Z]+\(' "$here/../java" | sed 's/DeviceKeys\.\(.*\)(/\1/' | sort -u)
for f in $called; do says "$d/out" | grep " $f(" | while IFS= read -r x; do grep -qxF "$x" "$d/stand-in" || { echo "keys.sh: the stand-in (emulator/keys) has no: $x" >&2; exit 1; }; done; done
echo "PASS the stand-in for test builds has what the app calls: $(echo $called)"
