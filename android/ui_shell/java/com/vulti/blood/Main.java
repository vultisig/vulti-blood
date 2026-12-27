package com.vulti.blood;

import android.app.Activity;
import android.content.Intent;
import android.content.res.Configuration;
import android.os.Build;
import android.os.Bundle;
import android.view.WindowManager;

import java.nio.charset.StandardCharsets;

import org.bloodlang.ui.BloodView;

/** The one screen there is: Blood draws all of it. EXPERIMENT, for test vaults alone. */
public final class Main extends Activity {
    /** Between onStart and onStop. */
    volatile boolean shown;
    /** Blood's view, and the camera's picture over it. */
    android.widget.FrameLayout over;
    private Runnable leave;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        // As the app's MainActivity: nothing of a vault in a screenshot or among the recent apps. A build to be tested shows it.
        if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) == 0)
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        getWindow().setDecorFitsSystemWindows(false);
        getWindow().setStatusBarColor(0);
        getWindow().setNavigationBarColor(0);
        Phone.begin(this);
        System.loadLibrary("app");
        BloodView view = new BloodView(this, BloodView.Blending.SRGB);
        view.setId(1);
        boolean dark = (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        view.setInitialSnapshot((getNoBackupFilesDir().getPath() + "\n" + getResources().getConfiguration().getLocales().toLanguageTags()
                + "\n" + (dark ? "dark" : "light")).getBytes(StandardCharsets.UTF_8));
        view.setDarkStatusBarIcons(!dark);
        over = new android.widget.FrameLayout(this);
        over.addView(view);
        setContentView(over);
        Phone.shows(view);
    }

    @Override protected void onStart() { super.onStart(); shown = true; Phone.tell(Phone.SHOWN); }

    /** Leaving the app locks the vault, as the app does; Blood knows what it is in the middle of. */
    @Override protected void onStop() {
        shown = false;
        Eye.stop();
        if (!isChangingConfigurations() && !Phone.away) Phone.tell(Phone.HIDDEN);
        super.onStop();
    }

    @Override protected void onDestroy() { Phone.end(this); super.onDestroy(); }

    @Override protected void onActivityResult(int code, int result, Intent i) { super.onActivityResult(code, result, i); Phone.back(code, result, i); }

    /** While the person may be at another device: the screen stays on. */
    void awake(boolean on) {
        if (on) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    }

    /** `then` once the person has said whether the camera may be used, now or before. While Android asks, the app does not lock. */
    void leaveForCamera(Runnable then) {
        if (checkSelfPermission("android.permission.CAMERA") == android.content.pm.PackageManager.PERMISSION_GRANTED) { then.run(); return; }
        leave = then;
        Phone.away = true;
        requestPermissions(new String[] {"android.permission.CAMERA"}, 2);
    }
    @Override public void onRequestPermissionsResult(int code, String[] what, int[] said) {
        super.onRequestPermissionsResult(code, what, said);
        Runnable then = leave;
        if (code != 2) return;
        Phone.away = false;
        leave = null;
        if (then != null) then.run();
    }

    /** Android 13 asks once; before, there is nothing to ask. */
    void askToNotify() { if (Build.VERSION.SDK_INT >= 33) requestPermissions(new String[] {"android.permission.POST_NOTIFICATIONS"}, 1); }
}
