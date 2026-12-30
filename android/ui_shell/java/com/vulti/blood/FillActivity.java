package com.vulti.blood;

import android.app.Activity;
import android.app.assist.AssistStructure;
import android.content.Intent;
import android.content.res.Configuration;
import android.os.Bundle;
import android.os.Parcelable;
import android.service.autofill.Dataset;
import android.service.autofill.FillResponse;
import android.view.WindowManager;
import android.view.autofill.AutofillManager;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

import org.bloodlang.ui.BloodView;

/**
 * Over the app that has the form, or that shared a page. The person's check comes at once, and mostly the logins go back without a thing drawn; what
 * has to be asked or shown is Blood's sheet (sheet.blood).
 */
public class FillActivity extends Activity {
    static final String PICK = "pick", CARDS = "cards";
    private Form form;
    private boolean started;
    boolean elsewhere;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) == 0) getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        getWindow().setDecorFitsSystemWindows(false);
        getWindow().setStatusBarColor(0);
        getWindow().setNavigationBarColor(0);
        setResult(RESULT_CANCELED);
        // Made anew by Android: what was asked for is over.
        if (state != null) { finish(); return; }
        if (elsewhere = elsewhere()) return;
        if (cards() ? !cardForm() : asks() == null) finish();
    }
    // Only the private AutoFill activity handles cards. Its subclasses
    // include the public Share activity, whose extras can come from any app.
    private boolean cards() { return getClass() == FillActivity.class && getIntent().getBooleanExtra(CARDS, false); }

    /** Read the form Android attached to this request, just as for a login. */
    private boolean cardForm() {
        AssistStructure s = getIntent().getParcelableExtra(AutofillManager.EXTRA_ASSIST_STRUCTURE);
        if (s == null) return false;
        try {
            Form found = Form.of(this, s);
            if (!found.card()) return false;
            form = found;
            return true;
        } catch (RuntimeException e) { return false; }
    }

    /** It is for the app itself, and this one is only the way to it. */
    boolean elsewhere() { return false; }

    /** What the sheet is opened with (`Sheet.open`); null: nothing. */
    String[] asks() {
        AssistStructure s = getIntent().getParcelableExtra(AutofillManager.EXTRA_ASSIST_STRUCTURE);
        if (s == null) return null;
        if (form == null) form = Form.of(this, s);
        if (form.site.isEmpty() && form.app.isEmpty()) return null;
        return new String[] {"fill", form.site, form.app, form.label, form.signers, form.past, form.page, form.takes(), getIntent().getBooleanExtra(PICK, false) ? "pick" : ""};
    }

    /** The system's check of the person needs an Activity that is in front. */
    @Override protected void onResume() {
        super.onResume();
        if (started || isFinishing() || elsewhere) return;
        started = true;
        Phone.over(this);
        String[] a = asks();
        if (cards()) { Phone.beside(() -> { String[] all = Phone.checked(Phone.words(this, "Fill a card")[0]) ? Phone.cards(true) : new String[0]; runOnUiThread(() -> { carded(all); finish(); }); }); return; }
        Phone.beside(() -> {
            long n = Phone.sheet(this, a);
            byte[] end = n == 0 ? Phone.given() : null;
            runOnUiThread(() -> {
                if (n != 0) draw(n);
                else if (Phone.current(this)) over(Phone.parts(end));
                else java.util.Arrays.fill(end, (byte) 0);
            });
        });
    }

    @Override public void onConfigurationChanged(Configuration config) {
        super.onConfigurationChanged(config);
        Phone.appearance(findViewById(2), dark(this));
    }

    private void draw(long n) {
        if (!Phone.current(this)) { Phone.forget(n); return; }
        BloodView v = new BloodView(this, BloodView.Blending.SRGB, BloodView.SurfaceMode.TRANSLUCENT);
        Phone.protectReader(v);
        v.setId(2);
        long ticket = Phone.draws(this, v);
        if (ticket == 0) { Phone.forget(n); return; }
        v.setInitialSnapshot(("sheet\n" + Long.toUnsignedString(n) + "\n" + Long.toUnsignedString(ticket)).getBytes(StandardCharsets.UTF_8));
        v.setDarkStatusBarIcons(!dark(this));
        v.setImportantForAutofill(android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
        setContentView(v);
        // The system may have switched theme while the sheet was opening.
        v.post(() -> Phone.appearance(v, dark(this)));
    }

    /** The parts of `told_of` (sheet_host.blood). */
    void over(String[] a) {
        if (isFinishing()) return;
        if (a.length > 0 && a[0].equals("L")) filled(a);
        else if (a.length == 3 && a[0].equals("A")) startActivity(Phone.saving(this, a[1], "", "", a[2]));
        finish();
    }

    private void filled(String[] a) {
        List<Dataset> all = new ArrayList<>();
        for (int i = 2; i + 5 <= a.length; i += 5) { Dataset d = Fill.filled(this, form, a[i], a[i + 1], a[i + 2], a[i + 3], !a[i + 4].isEmpty()); if (d != null) all.add(d); }
        if (all.isEmpty()) return;
        Parcelable back;
        // "Another login…" was a row, and one row is its answer.
        if (getIntent().getBooleanExtra(PICK, false)) back = all.get(0);
        else {
            FillResponse.Builder r = new FillResponse.Builder();
            for (Dataset d : all) r.addDataset(d);
            if (a[1].isEmpty() && !form.app.isEmpty() && form.page.isEmpty()) r.addDataset(Fill.another(this, form));
            back = r.build();
        }
        setResult(RESULT_OK, new Intent().putExtra(AutofillManager.EXTRA_AUTHENTICATION_RESULT, back));
    }

    /** Of each its name, number, expiry, code and holder, out of the open vault; there may be none any more. */
    private void carded(String[] a) {
        if (!Phone.current(this) || form == null) return;
        FillResponse.Builder r = new FillResponse.Builder();
        boolean any = false;
        for (int i = 0; i + 5 <= a.length; i += 5) { Dataset d = Fill.card(this, form, a[i], a[i + 1], a[i + 2], a[i + 3], a[i + 4]); if (d != null) { r.addDataset(d); any = true; } }
        if (any) setResult(RESULT_OK, new Intent().putExtra(AutofillManager.EXTRA_AUTHENTICATION_RESULT, r.build()));
    }

    static boolean dark(Activity a) { return (a.getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES; }

    /** Left for another app: nobody waits for it any more. */
    @Override protected void onStop() { super.onStop(); if (!isChangingConfigurations() && !isFinishing()) finish(); }
    @Override protected void onDestroy() { Phone.under(this); super.onDestroy(); }
}
