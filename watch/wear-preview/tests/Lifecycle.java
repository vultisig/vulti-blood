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
        java.lang.System.out.println(checks + " lifecycle checks passed");
    }
}
