package com.vulti.blood;

import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;

/**
 * While what was just saved still goes to the person's other devices, after the app was left (blood/ui_app/core/leaving.blood): Android stops the threads of an
 * app that nobody sees and that has nothing running within seconds, and this is what runs. It does nothing itself, shows nothing, and needs no permission: for some
 * minutes after an app was left it may have a service. The vault may be open by then (decision 104). Blood ends it; if it does not, it ends itself.
 */
public final class Leaving extends Service {
    private static final long MOST = 25_000;
    private final Handler end = new Handler(Looper.getMainLooper());

    /** False: Android does not let it, and the app goes on for as long as it is given. */
    static boolean hold(Context c, boolean on) {
        Intent i = new Intent(c, Leaving.class);
        if (!on) return c.stopService(i);
        try { return c.startService(i) != null; } catch (IllegalStateException | SecurityException e) { return false; }
    }

    @Override public int onStartCommand(Intent i, int flags, int id) {
        end.removeCallbacksAndMessages(null);
        end.postDelayed(this::stopSelf, MOST);
        return START_NOT_STICKY;
    }

    @Override public void onDestroy() { end.removeCallbacksAndMessages(null); super.onDestroy(); }

    @Override public IBinder onBind(Intent i) { return null; }
}
