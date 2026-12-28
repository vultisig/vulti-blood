package com.vulti.blood;

import android.content.Intent;
import android.net.Uri;

import java.util.ArrayList;
import java.util.List;

/** Vulti in the share sheet and in "Open with" (ShareActivity.kt): a page's address, for Get or a new login; files go on to the app. */
public final class ShareActivity extends FillActivity {
    @Override String[] asks() {
        String t = Intent.ACTION_SEND.equals(getIntent().getAction()) ? getIntent().getStringExtra(Intent.EXTRA_TEXT) : null;
        return new String[] {"share", t == null ? "" : t.substring(0, Math.min(t.length(), 1 << 16))};
    }

    /** Only what another app lends: no path, which could be one of Vulti's own. */
    private List<Uri> files() {
        Intent i = getIntent();
        List<Uri> all = new ArrayList<>(), out = new ArrayList<>();
        if (Intent.ACTION_SEND.equals(i.getAction())) all.add(i.getParcelableExtra(Intent.EXTRA_STREAM));
        else if (Intent.ACTION_SEND_MULTIPLE.equals(i.getAction())) { ArrayList<Uri> a = i.getParcelableArrayListExtra(Intent.EXTRA_STREAM); if (a != null) all.addAll(a); }
        else if (Intent.ACTION_VIEW.equals(i.getAction())) all.add(i.getData());
        for (Uri u : all) if (u != null && "content".equals(u.getScheme())) out.add(u);
        return out;
    }

    @Override boolean elsewhere() {
        List<Uri> all = files();
        if (all.isEmpty()) return false;
        Phone.beside(() -> { boolean any = Phone.files(this, all); runOnUiThread(() -> { if (any) startActivity(Phone.toMain(this)); finish(); }); });
        return true;
    }
}
