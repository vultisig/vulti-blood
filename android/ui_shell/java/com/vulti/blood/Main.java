package com.vulti.blood;

import android.app.Activity;
import android.content.res.Configuration;
import android.os.Bundle;
import android.view.WindowManager;

import java.nio.charset.StandardCharsets;

import org.bloodlang.ui.BloodView;

/** The one screen there is: Blood draws all of it. EXPERIMENT, for test vaults alone. */
public final class Main extends Activity {
    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        // As the app's MainActivity: nothing of a vault in a screenshot or among the recent apps. A build to be tested shows it.
        if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) == 0)
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        getWindow().setDecorFitsSystemWindows(false);
        getWindow().setStatusBarColor(0);
        getWindow().setNavigationBarColor(0);
        System.loadLibrary("app");
        BloodView view = new BloodView(this, BloodView.Blending.SRGB);
        view.setId(1);
        boolean dark = (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        view.setInitialSnapshot((getFilesDir().getPath() + "\n" + getResources().getConfiguration().getLocales().get(0).toLanguageTag()
                + "\n" + (dark ? "dark" : "light")).getBytes(StandardCharsets.UTF_8));
        view.setDarkStatusBarIcons(!dark);
        setContentView(view);
    }
}
