package org.vulti.watchpreview;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.view.KeyEvent;
import android.widget.FrameLayout;
import org.bloodlang.ui.BloodView;

/** Unexported fixture host. No phone connection, system credentials or live decisions. */
public final class PreviewActivity extends Activity {
    private FrameLayout root;
    private boolean resumed, focused, destroyed;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        System.loadLibrary("watch_preview");
        if (Build.VERSION.SDK_INT >= 30) getWindow().setDecorFitsSystemWindows(false);
        root = new FrameLayout(this);
        setContentView(root);
    }

    @Override protected void onResume() {
        super.onResume();
        resumed = true;
        focused = hasWindowFocus();
        sync();
    }

    @Override public void onWindowFocusChanged(boolean current) {
        super.onWindowFocusChanged(current);
        focused = current;
        sync();
    }

    @Override protected void onPause() {
        resumed = false;
        sync();
        super.onPause();
    }

    @Override protected void onStop() {
        resumed = false;
        sync();
        super.onStop();
    }

    @Override protected void onDestroy() {
        destroyed = true;
        sync();
        super.onDestroy();
    }

    private boolean active() {
        return root != null && resumed && focused && !destroyed;
    }

    // Detaching retires the old render token. Never bring back an invitation
    // across a pause, lost focus or recreation, even if an old callback arrives.
    private void sync() {
        if (root == null) return;
        if (!active()) root.removeAllViews();
        else if (root.getChildCount() == 0) show(1);
    }

    private void show(int fixture) { presentPreview(new byte[]{(byte) fixture}); }

    // In-package synthetic host only. BloodView copies the initial bytes.
    // Blood validates the format and owns every label and action.
    void presentPreview(byte[] presentation) {
        if (!active()) return;
        root.removeAllViews();
        // A missing or oversized replacement also retires the question.
        if (presentation == null || presentation.length == 0 || presentation.length > 398)
            presentation = new byte[]{1}; // neutral Ready fixture
        BloodView view = new BloodView(this, BloodView.Blending.SRGB);
        view.setSaveFromParentEnabled(false);
        view.setSaveEnabled(false);
        view.setBoostAnimations(false);
        view.setInitialSnapshot(presentation);
        root.addView(view);
        view.requestFocus();
    }

    // Only local test keys switch fixtures. No intent extras or saved payload.
    @Override public boolean dispatchKeyEvent(KeyEvent event) {
        int key = event.getKeyCode();
        if (key >= KeyEvent.KEYCODE_1 && key <= KeyEvent.KEYCODE_5) {
            if (active() && event.getAction() == KeyEvent.ACTION_DOWN && event.getRepeatCount() == 0) show(key - KeyEvent.KEYCODE_1 + 1);
            return true;
        }
        return super.dispatchKeyEvent(event);
    }
}
