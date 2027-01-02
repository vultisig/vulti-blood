package com.vulti.blood;

import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;

// One private, versioned copy per app installation. No user data is passed
// to the downloader. The location and expected bytes are part of the app.
final class OcrModels {
    private static final String ROOT = "https://raw.githubusercontent.com/vultisig/vulti-blood/fe8efa2a8d112163d38e2901d5649c3171ef13e8/android/ocr/";
    private static final String[] NAMES = {"det.ort", "rec.ort", "en_dict.txt"};
    private static final int[] SIZE = {2469120, 9012104, 190};
    private static final String[] SHA = {
        "02394b93ef2c1d9de96f69c0f75b705e04c020f920a52c8cb36e56b42b1f4168",
        "8766d042ff697ba6d25a7d8c53b6b456cd25fc8e2533dbaf254d26f52d95f944",
        "5662df9d2d03f0e8ca0d3b0649d6acbab904b6a14b3d3521463c71c37c668ce3"
    };
    interface Download { byte[] get(String url, int limit) throws IOException; }
    private final File dir;
    private volatile boolean checked;

    OcrModels(File root) { dir = new File(root, "ocr-en-v3-1"); }

    private static boolean valid(int i, byte[] data) {
        if (data == null || data.length != SIZE[i]) return false;
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(data);
            for (int k = 0; k < digest.length; k++) {
                if ((digest[k] & 255) != Integer.parseInt(SHA[i].substring(2*k, 2*k+2), 16)) return false;
            }
            return true;
        } catch (NoSuchAlgorithmException e) { throw new AssertionError(e); }
    }

    private byte[] load(int i) {
        File file = new File(dir, NAMES[i]);
        if (file.length() != SIZE[i]) return null;
        try {
            byte[] data = Files.readAllBytes(file.toPath());
            return valid(i, data) ? data : null;
        } catch (IOException e) { return null; }
    }

    synchronized boolean ready() {
        for (int i = 0; i < NAMES.length; i++) {
            if (checked ? new File(dir, NAMES[i]).length() != SIZE[i] : load(i) == null) {
                checked = false;
                return false;
            }
        }
        checked = true;
        return true;
    }

    byte[] asset(String name) {
        for (int i = 0; i < NAMES.length; i++) {
            if (!name.equals("ocr/" + NAMES[i])) continue;
            byte[] data = load(i);
            if (data == null) checked = false;
            return data;
        }
        return null;
    }

    synchronized void install(Download download) throws IOException {
        checked = false;
        if (!dir.isDirectory() && !dir.mkdirs()) throw new IOException();
        for (int i = 0; i < NAMES.length; i++) {
            if (load(i) != null) continue;
            byte[] data = download.get(ROOT + NAMES[i], SIZE[i]);
            if (!valid(i, data)) throw new IOException();
            File temp = new File(dir, NAMES[i] + ".part");
            try {
                Files.write(temp.toPath(), data);
                Files.move(temp.toPath(), new File(dir, NAMES[i]).toPath(),
                    StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            } finally { Files.deleteIfExists(temp.toPath()); }
        }
        if (!ready()) throw new IOException();
    }
}
