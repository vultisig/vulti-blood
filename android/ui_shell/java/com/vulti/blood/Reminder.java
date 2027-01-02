package com.vulti.blood;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;

import java.util.Calendar;

/**
 * The daily reminder of saves that wait, as the app's Reminder.kt: at 10:00, once the oldest has waited 12 hours, each day until none
 * waits. Blood says what waits and with which words; they are kept here for the alarm, and name nothing but how many there are.
 */
public final class Reminder extends BroadcastReceiver {
    static final String FROM = "reminded";
    private static final String CHANNEL = "unsynced", FIRE = "com.vulti.blood.REMIND";
    private static final long OLD = 12 * 60 * 60 * 1000L;

    private static SharedPreferences kept(Context c) { return c.getSharedPreferences("reminder", Context.MODE_PRIVATE); }

    /** `oldest`: when the oldest waiting save was made, in Unix seconds; 0: none waits. */
    static void set(Context c, long oldest, String words) {
        kept(c).edit().putLong("oldest", oldest * 1000).putString("words", words).apply();
        if (oldest == 0) { c.getSystemService(AlarmManager.class).cancel(alarm(c)); c.getSystemService(NotificationManager.class).cancel(1); }
        else arm(c);
    }

    private static PendingIntent alarm(Context c) {
        return PendingIntent.getBroadcast(c, 0, new Intent(c, Reminder.class).setAction(FIRE), PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    private static void arm(Context c) {
        Calendar at = Calendar.getInstance();
        long now = at.getTimeInMillis();
        at.set(Calendar.HOUR_OF_DAY, 10);
        at.set(Calendar.MINUTE, 0);
        at.set(Calendar.SECOND, 0);
        at.set(Calendar.MILLISECOND, 0);
        if (at.getTimeInMillis() <= now) at.add(Calendar.DAY_OF_YEAR, 1);
        // Within a quarter of an hour after it: that needs no permission for exact alarms.
        c.getSystemService(AlarmManager.class).setWindow(AlarmManager.RTC_WAKEUP, at.getTimeInMillis(), 15 * 60_000L, alarm(c));
    }

    /** The alarm; and a start of the phone, an update or another clock, after which it is armed again. */
    @Override public void onReceive(Context c, Intent i) {
        long oldest = kept(c).getLong("oldest", 0);
        if (oldest == 0) return;
        if (FIRE.equals(i.getAction()) && System.currentTimeMillis() - oldest > OLD) show(c, kept(c).getString("words", ""));
        arm(c);
    }

    private static void show(Context c, String words) {
        NotificationManager n = c.getSystemService(NotificationManager.class);
        n.createNotificationChannel(new NotificationChannel(CHANNEL, "Unsynced passwords", NotificationManager.IMPORTANCE_DEFAULT));
        PendingIntent open = PendingIntent.getActivity(c, 0, new Intent(c, Main.class).putExtra(FROM, true).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        // Android 13 shows nothing of it where the person said no.
        n.notify(1, new Notification.Builder(c, CHANNEL).setSmallIcon(android.R.drawable.ic_lock_lock).setContentText(words).setStyle(new Notification.BigTextStyle().bigText(words))
                .setContentIntent(open).setAutoCancel(true).setVisibility(Notification.VISIBILITY_PUBLIC).build());
    }
}
