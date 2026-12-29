package com.vulti.blood;

import android.content.ClipData;
import android.content.Intent;
import android.net.Uri;

import java.util.ArrayList;
import java.util.List;

/** Vulti in the share sheet and in "Open with" (ShareActivity.kt): a page's address, for Get or a new login; files go on to the app. */
public final class ShareActivity extends FillActivity {
    @Override String[] asks() {
        Intent i = getIntent();
        CharSequence t = null;
        if (Intent.ACTION_SEND.equals(i.getAction())) try {
            t = i.getCharSequenceExtra(Intent.EXTRA_TEXT);
            ClipData clip = i.getClipData();
            // Read text directly. Coercion can open a URI supplied by another app.
            if (t == null && clip != null && clip.getItemCount() > 0) t = clip.getItemAt(0).getText();
        } catch (RuntimeException e) { return null; }
        return new String[] {"share", t == null ? "" : t.subSequence(0, Math.min(t.length(), 1 << 16)).toString()};
    }

    /** Only what another app lends: no path, which could be one of Vulti's own. */
    private static void collect(List<Uri> out, Object item) {
        if (item instanceof Uri u && "content".equals(u.getScheme())) out.add(u);
    }

    private List<Uri> files() {
        Intent i = getIntent();
        List<Uri> out = new ArrayList<>();
        boolean send = Intent.ACTION_SEND.equals(i.getAction());
        try {
            if (Intent.ACTION_VIEW.equals(i.getAction())) collect(out, i.getData());
            else if (send || Intent.ACTION_SEND_MULTIPLE.equals(i.getAction())) {
                if (send) collect(out, i.getParcelableExtra(Intent.EXTRA_STREAM));
                else {
                    List<?> all = i.getParcelableArrayListExtra(Intent.EXTRA_STREAM);
                    if (all != null) for (Object item : all) {
                        collect(out, item);
                        if (out.size() == Phone.FILES) break;
                    }
                }
                // The system can mirror the same streams into ClipData.
                ClipData clip = i.getClipData();
                if (out.isEmpty() && clip != null) {
                    for (int n = 0; n < clip.getItemCount(); n++) {
                        collect(out, clip.getItemAt(n).getUri());
                        if (out.size() == (send ? 1 : Phone.FILES)) break;
                    }
                }
            }
        } catch (RuntimeException e) { out.clear(); }
        return out;
    }

    @Override boolean elsewhere() {
        List<Uri> all = files();
        if (all.isEmpty()) return false;
        Phone.beside(() -> {
            Phone.SharedFiles batch = Phone.files(this, all);
            runOnUiThread(() -> {
                if (isFinishing() || isDestroyed()) {
                    if (batch != null) Phone.beside(batch::discard);
                    return;
                }
                if (batch != null) {
                    batch.publish();
                    startActivity(Phone.toMain(this));
                }
                finish();
            });
        });
        return true;
    }
}
