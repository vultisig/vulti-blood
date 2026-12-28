package com.vulti.blood;

import android.app.PendingIntent;
import android.app.assist.AssistStructure;
import android.content.Context;
import android.content.Intent;
import android.content.IntentSender;
import android.os.Build;
import android.os.CancellationSignal;
import android.service.autofill.AutofillService;
import android.service.autofill.Dataset;
import android.service.autofill.Field;
import android.service.autofill.FillCallback;
import android.service.autofill.FillContext;
import android.service.autofill.FillRequest;
import android.service.autofill.FillResponse;
import android.service.autofill.Presentations;
import android.service.autofill.SaveCallback;
import android.service.autofill.SaveInfo;
import android.service.autofill.SaveRequest;
import android.view.autofill.AutofillId;
import android.view.autofill.AutofillValue;
import android.widget.RemoteViews;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Android's AutoFill, as the app's Autofill.kt answers it: one row, "Vulti: Get northbank.example", which opens {@link FillActivity}. What is in the
 * vault is looked at there, after the person's check, and never here. What was typed into a form goes to the app's own form to be saved.
 */
public final class Fill extends AutofillService {
    private static final AtomicInteger codes = new AtomicInteger(1);

    @Override public void onFillRequest(FillRequest r, CancellationSignal stop, FillCallback back) {
        AssistStructure s = last(r.getFillContexts());
        Phone.beside(() -> { FillResponse a = null; try { if (s != null) a = answer(s); } catch (RuntimeException e) { /* nothing is offered */ } back.onSuccess(a); });
    }
    @Override public void onSaveRequest(SaveRequest r, SaveCallback back) {
        AssistStructure s = last(r.getFillContexts());
        Phone.beside(() -> { IntentSender a = null; try { if (s != null) a = save(s); } catch (RuntimeException e) { /* nothing is saved */ } if (a == null) back.onSuccess(); else back.onSuccess(a); });
    }
    private static AssistStructure last(List<FillContext> all) { return all.isEmpty() ? null : all.get(all.size() - 1).getStructure(); }

    private FillResponse answer(AssistStructure s) {
        Form f = Form.of(this, s);
        // A card only while a vault is open here, beside the page: what a locked phone has to hand holds none whole.
        if (f.card()) return Phone.cards(false).length == 0 ? null : opens(f.cardIds(), Phone.words(this, "Vulti: fill a card")[0], new Intent(this, FillActivity.class).putExtra(FillActivity.CARDS, true)).build();
        if (f.ids().length == 0 || (f.site.isEmpty() && f.app.isEmpty())) return null;
        String[] is = Phone.serves(this, f);
        if (is == null || is[3].equals("-") || (f.site.isEmpty() && !f.signIn() && is[1].isEmpty())) return null;
        SaveInfo save = saves(f);
        if (is[0].isEmpty()) return null;
        String name = !f.site.isEmpty() ? f.site : !is[3].isEmpty() ? is[3] : f.label;
        FillResponse.Builder out = opens(f.ids(), Phone.words(this, f.user.isEmpty() && f.password.isEmpty() ? "Vulti: code for {0}" : "Vulti: Get {0}")[0].replace("{0}", name), new Intent(this, FillActivity.class));
        if (save != null) out.setSaveInfo(save);
        return out.build();
    }

    /** One row, which opens Vulti over the page. */
    private FillResponse.Builder opens(AutofillId[] ids, String said, Intent i) {
        RemoteViews row = row(this, said, false);
        // Mutable: Android puts the form into it, which FillActivity reads again.
        IntentSender open = PendingIntent.getActivity(this, codes.getAndIncrement(), i, PendingIntent.FLAG_CANCEL_CURRENT | PendingIntent.FLAG_MUTABLE).getIntentSender();
        FillResponse.Builder out = new FillResponse.Builder();
        if (Build.VERSION.SDK_INT >= 33) out.setAuthentication(ids, open, new Presentations.Builder().setMenuPresentation(row).build());
        else out.setAuthentication(ids, open, row);
        return out;
    }

    /** With a code alone there is nothing to save. */
    private static SaveInfo saves(Form f) {
        if (f.password.isEmpty()) return null;
        SaveInfo.Builder b = new SaveInfo.Builder(SaveInfo.SAVE_DATA_TYPE_PASSWORD | (f.user.isEmpty() ? 0 : SaveInfo.SAVE_DATA_TYPE_USERNAME), f.password.toArray(new AutofillId[0]));
        if (!f.user.isEmpty()) b.setOptionalIds(f.user.toArray(new AutofillId[0]));
        return b.setFlags(SaveInfo.FLAG_SAVE_ON_ALL_VIEWS_INVISIBLE).build();
    }

    private IntentSender save(AssistStructure s) {
        Form f = Form.of(this, s);
        if (f.typedPassword.isEmpty() || (f.site.isEmpty() && f.app.isEmpty())) return null;
        String[] is = Phone.serves(this, f);
        if (is == null || is[0].isEmpty() || is[3].equals("-")) return null;
        // From an app: its page, the site it is linked to, or a guess by its name, for the person to look at.
        String site = !f.site.isEmpty() ? f.site : !is[3].isEmpty() ? is[3] : !is[1].isEmpty() ? is[1] : is[2];
        return PendingIntent.getActivity(this, codes.getAndIncrement(), Phone.saving(this, site, f.typedUser, f.typedPassword, ""), PendingIntent.FLAG_CANCEL_CURRENT | PendingIntent.FLAG_IMMUTABLE).getIntentSender();
    }

    /** A row of the list; `recent`: with the clock at its end. */
    static RemoteViews row(Context c, String text, boolean recent) {
        RemoteViews v = new RemoteViews(c.getPackageName(), android.R.layout.simple_list_item_1);
        v.setTextViewText(android.R.id.text1, text);
        if (recent) {
            v.setTextViewCompoundDrawablesRelative(android.R.id.text1, 0, 0, c.getResources().getIdentifier("symbol_clock_arrow_circlepath", "drawable", c.getPackageName()), 0);
            v.setContentDescription(android.R.id.text1, Phone.words(c, "{0}, recent")[0].replace("{0}", text));
        }
        return v;
    }

    /** What one login puts in the form; null: nothing. `code`: "" for none. */
    static Dataset filled(Context c, Form f, String user, String password, String code, String account, boolean recent) {
        List<AutofillId> ids = new ArrayList<>();
        List<String> values = new ArrayList<>();
        if (!password.isEmpty()) {
            for (AutofillId i : f.user) { ids.add(i); values.add(user); }
            for (AutofillId i : f.password) { ids.add(i); values.add(password); }
        }
        boolean only = ids.isEmpty();
        if (!code.isEmpty()) for (AutofillId i : f.code) { ids.add(i); values.add(code); }
        if (!code.isEmpty() && code.length() == f.boxes.size()) for (int k = 0; k < f.boxes.size(); k++) { ids.add(f.boxes.get(k)); values.add(code.substring(k, k + 1)); }
        if (ids.isEmpty()) return null;
        String name = !user.isEmpty() ? user : !account.isEmpty() ? account : "Vulti";
        RemoteViews row = row(c, only ? Phone.words(c, "One-time code: {0}")[0].replace("{0}", name) : name, recent);
        Dataset.Builder b = Build.VERSION.SDK_INT >= 33 ? new Dataset.Builder(new Presentations.Builder().setMenuPresentation(row).build()) : new Dataset.Builder(row);
        for (int k = 0; k < ids.size(); k++) {
            if (Build.VERSION.SDK_INT >= 33) b.setField(ids.get(k), new Field.Builder().setValue(AutofillValue.forText(values.get(k))).build());
            else b.setValue(ids.get(k), AutofillValue.forText(values.get(k)));
        }
        return b.build();
    }

    /** One card; null: nothing here takes any of it. */
    static Dataset card(Context c, Form f, String name, String number, String expiry, String cvv, String holder) {
        Map<AutofillId, AutofillValue> all = f.with(number, expiry, cvv, holder);
        if (all.isEmpty()) return null;
        RemoteViews row = row(c, name, false);
        Dataset.Builder b = Build.VERSION.SDK_INT >= 33 ? new Dataset.Builder(new Presentations.Builder().setMenuPresentation(row).build()) : new Dataset.Builder(row);
        for (Map.Entry<AutofillId, AutofillValue> e : all.entrySet()) if (Build.VERSION.SDK_INT >= 33) b.setField(e.getKey(), new Field.Builder().setValue(e.getValue()).build()); else b.setValue(e.getKey(), e.getValue());
        return b.build();
    }

    /** The last row in an app: another login, saved elsewhere or of another account. */
    static Dataset another(Context c, Form f) {
        IntentSender open = PendingIntent.getActivity(c, 0, new Intent(c, FillActivity.class).putExtra(FillActivity.PICK, true), PendingIntent.FLAG_CANCEL_CURRENT | PendingIntent.FLAG_MUTABLE).getIntentSender();
        RemoteViews row = row(c, Phone.words(c, "Another login…")[0], false);
        Dataset.Builder b = Build.VERSION.SDK_INT >= 33 ? new Dataset.Builder(new Presentations.Builder().setMenuPresentation(row).build()) : new Dataset.Builder(row);
        for (AutofillId i : f.ids()) if (Build.VERSION.SDK_INT >= 33) b.setField(i, null); else b.setValue(i, null);
        return b.setAuthentication(open).build();
    }
}
