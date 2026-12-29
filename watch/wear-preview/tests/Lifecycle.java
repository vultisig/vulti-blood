package org.vulti.watchpreview;

import android.os.Bundle;
import android.view.KeyEvent;
import org.bloodlang.ui.BloodView;

// Replaces only the library loader in this test package.
class System {
    static void loadLibrary(String library) { if (!library.equals("watch_preview")) throw new AssertionError(); }
}

public class Lifecycle {
    private static int checks;
    static BloodView expect(PreviewActivity host, int code) {
        checks++;
        BloodView child = host.content.child;
        if (code == 0) {
            if (child != null) throw new AssertionError("fixture survived suspension");
        } else if (child == null || child.initial.length != 1 || child.initial[0] != code
                || !child.focus || child.save || child.parentSave || child.boost) {
            throw new AssertionError("unexpected fixture " + code);
        }
        return child;
    }
    static void select(PreviewActivity host, int code) {
        if (!host.dispatchKeyEvent(new KeyEvent(KeyEvent.KEYCODE_1 + code - 1, KeyEvent.ACTION_DOWN, 0)))
            throw new AssertionError("fixture key not handled");
    }
    static byte[] sample() {
        byte[] title = "Helfen?".getBytes(java.nio.charset.StandardCharsets.UTF_8);
        byte[] detail = "Bestätigen".getBytes(java.nio.charset.StandardCharsets.UTF_8);
        return java.nio.ByteBuffer.allocate(14 + title.length + detail.length)
                .order(java.nio.ByteOrder.LITTLE_ENDIAN).put((byte) 0x81).put((byte) 2)
                .putLong(0x0102030405060708L).putShort((short) title.length).putShort((short) detail.length)
                .put(title).put(detail).array();
    }
    public static void main(String[] args) {
        PreviewActivity host = new PreviewActivity();
        host.onCreate(new Bundle());
        host.onWindowFocusChanged(true);
        select(host, 2);
        expect(host, 0);
        host.onResume();
        expect(host, 1);
        for (int i = 1; i <= 5; i++) { select(host, i); expect(host, i); }
        select(host, 2);
        BloodView old = expect(host, 2);
        host.dispatchKeyEvent(new KeyEvent(KeyEvent.KEYCODE_1, 1, 0));
        host.dispatchKeyEvent(new KeyEvent(KeyEvent.KEYCODE_1, KeyEvent.ACTION_DOWN, 1));
        host.onWindowFocusChanged(true);
        if (expect(host, 2) != old) throw new AssertionError("duplicate callback reset the view");
        host.onWindowFocusChanged(false);
        expect(host, 0);
        select(host, 2);
        expect(host, 0);
        host.onWindowFocusChanged(true);
        if (expect(host, 1) == old) throw new AssertionError("old view reused");
        select(host, 2);
        host.onPause();
        expect(host, 0);
        host.onWindowFocusChanged(true);
        expect(host, 0);
        host.onStop();
        host.onResume();
        expect(host, 1);
        host.onDestroy();
        host.onWindowFocusChanged(true);
        select(host, 2);
        expect(host, 0);
        if (host.dispatchKeyEvent(new KeyEvent(4, 0, 0))) throw new AssertionError("Back swallowed");
        PreviewActivity other = new PreviewActivity();
        other.onCreate(new Bundle());
        other.onResume();
        expect(other, 0);
        other.onWindowFocusChanged(true);
        expect(other, 1);
        host.presentPreview(sample());
        expect(host, 0);
        for (byte[] invalid : new byte[][]{null, new byte[0], new byte[399]}) {
            other.presentPreview(sample());
            BloodView invite = other.content.child;
            if (invite == null || !java.util.Arrays.equals(invite.initial, sample()))
                throw new AssertionError("test invitation missing");
            other.presentPreview(invalid);
            if (expect(other, 1) == invite) throw new AssertionError("stale question retained");
        }
        byte[] record = sample();
        other.presentPreview(record);
        BloodView localized = other.content.child;
        java.util.Arrays.fill(record, (byte) 0);
        if (localized == null || !java.util.Arrays.equals(localized.initial, sample())
                || localized.save || localized.parentSave || localized.boost || !localized.focus)
            throw new AssertionError("localized view did not own its presentation");
        checks++;
        other.onWindowFocusChanged(false);
        other.presentPreview(sample());
        expect(other, 0);
        other.onWindowFocusChanged(true);
        expect(other, 1);
        other.onPause();
        other.presentPreview(sample());
        expect(other, 0);
        other.onResume();
        expect(other, 1);
        java.lang.System.out.println(checks + " lifecycle checks passed");
    }
}
