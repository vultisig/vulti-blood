package com.vulti.blood;

import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import android.os.BatteryManager;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;

/**
 * A look for news while the app is out of sight, in a test build with VB_LOOKS=1 alone, to measure what it takes of the battery (reports/net/phone-away.md).
 * Android says when: every quarter of an hour at the most, later while the phone dozes. The vault is locked, and the app looks only if it is still in memory.
 * Each time leaves a line in files/looks.txt: when, the battery, and what came of it in numbers; no device, address or name.
 */
public final class Looks extends JobService {
    private static final int ID = 97;
    private static final long EVERY = 15 * 60_000L;
    private static Looks on;
    private static JobParameters job;

    static boolean next(Context c) {
        JobScheduler s = c.getSystemService(JobScheduler.class);
        if (s.getPendingJob(ID) != null) return true;
        return s.schedule(new JobInfo.Builder(ID, new ComponentName(c, Looks.class)).setPeriodic(EVERY).setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setRequiresBatteryNotLow(true).build()) == JobScheduler.RESULT_SUCCESS;
    }

    static void line(Context c, String what) {
        BatteryManager b = c.getSystemService(BatteryManager.class);
        String t = System.currentTimeMillis() / 1000 + "\t" + b.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) + "%\t" + b.getIntProperty(BatteryManager.BATTERY_PROPERTY_CHARGE_COUNTER) + "\t" + (b.isCharging() ? "charging" : "") + "\t" + what + "\n";
        try (FileOutputStream f = new FileOutputStream(new File(c.getFilesDir(), "looks.txt"), true)) { f.write(t.getBytes(StandardCharsets.UTF_8)); } catch (IOException e) { /* a line less */ }
    }

    @Override public boolean onStartJob(JobParameters p) {
        String not = Phone.look();
        if (not != null) { line(this, not); return false; }
        on = this;
        job = p;
        return true;
    }

    /** What it came to (`app.auto.look_said`); from any thread. 0: none was begun. */
    static boolean done(int said) {
        Looks l = on;
        JobParameters p = job;
        on = null;
        job = null;
        if (l == null) return false;
        line(l, said == 0 ? "no use" : "looked " + (said >> 16) + " s, " + (said >> 8 & 255) + " there, " + ((said & 1) == 1 ? "news" : "nothing"));
        l.jobFinished(p, false);
        return true;
    }

    @Override public boolean onStopJob(JobParameters p) {
        if (on == this) { on = null; job = null; line(this, "cut off"); }
        return false;
    }
}
