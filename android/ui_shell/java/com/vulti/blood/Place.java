package com.vulti.blood;

import android.content.Context;
import android.content.pm.PackageManager;

import java.io.File;

/**
 * Where this app keeps its vault. In a build that takes the released app's place (apk.sh, REPLACES_RELEASED) that is the released app's own folder
 * (FileStore.kt, `root`), under its names and by its keys; in any other the folder that Android does not back up.
 */
final class Place {
    private Place() {}
    static Boolean released;

    static synchronized boolean released(Context c) {
        if (released == null) {
            try {
                android.os.Bundle said = c.getPackageManager().getApplicationInfo(c.getPackageName(), PackageManager.GET_META_DATA).metaData;
                released = said != null && "yes".equals(said.getString("com.vulti.blood.released"));
            } catch (PackageManager.NameNotFoundException e) { throw new IllegalStateException(e); }
        }
        return released;
    }

    /** Entry (phone.blood, `front`) knows the released app's folder by its name. */
    static File files(Context c) {
        File all = c.getNoBackupFilesDir();
        if (!released(c)) return all;
        File own = new File(all, "vulti");
        own.mkdirs();
        return own;
    }
}
