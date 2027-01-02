package com.vulti.blood;

import android.app.AlarmManager;
import android.app.KeyguardManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.Handler;
import android.os.Looper;

/**
 * A vault that was left open locks with the phone, or after a quarter of an hour (decision 104). Android stops an app that nobody sees, so an alarm wakes it to look:
 * Blood says when (`Front.looks_next`). The alarm needs no permission and may come late; what it missed is looked at as the app comes back, before anything is drawn.
 */
public final class Guard extends BroadcastReceiver {
    /** How long Android leaves the app awake for the lock and the wiping: under the ten seconds after which it would call it stuck. */
    private static final long AWAKE = 8_000;
    private static final Handler main = new Handler(Looper.getMainLooper());
    private static boolean begun;

    private static PendingIntent alarm(Context c) {
        return PendingIntent.getBroadcast(c, 0, new Intent(c, Guard.class), PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    /** At `ms` since the phone was started, sleep counted; 0: none. */
    static boolean at(Context c, long ms) {
        AlarmManager all = c.getSystemService(AlarmManager.class);
        if (ms == 0) all.cancel(alarm(c));
        else all.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, ms, alarm(c));
        return true;
    }

    /** Once for each run of the app. Android tells these two to an app that runs, and to one that it stopped as it lets it run again. */
    static synchronized void begin(Context c) {
        if (begun) return;
        begun = true;
        IntentFilter f = new IntentFilter(Intent.ACTION_SCREEN_OFF);
        f.addAction(Intent.ACTION_USER_PRESENT);
        c.registerReceiver(new BroadcastReceiver() {
            @Override public void onReceive(Context x, Intent i) {
                // The person unlocked it: so it was locked, however short.
                if (Intent.ACTION_USER_PRESENT.equals(i.getAction())) { if (x.getSystemService(KeyguardManager.class).isDeviceSecure()) Phone.tell(Phone.LOCKED); return; }
                Phone.tell(Phone.DARK);
                // The lock may come some seconds after the screen went dark, by the person's own setting.
                for (long ms : new long[] {0, 1_000, 6_000, 31_000}) main.postDelayed(() -> look(x), ms);
            }
        }, f);
    }

    /** The phone is locked, or its lock stands in front. Without a lock of its own it never is. */
    static boolean locked(Context c) {
        KeyguardManager k = c.getSystemService(KeyguardManager.class);
        return k.isDeviceSecure() && (k.isDeviceLocked() || k.isKeyguardLocked());
    }
    static void look(Context c) { if (locked(c)) Phone.tell(Phone.LOCKED); }

    @Override public void onReceive(Context c, Intent i) {
        // The app was ended meanwhile: nothing is open.
        if (!Phone.tell(locked(c) ? Phone.LOCKED : Phone.RANG)) return;
        PendingResult awake = goAsync();
        main.postDelayed(awake::finish, AWAKE);
    }
}
