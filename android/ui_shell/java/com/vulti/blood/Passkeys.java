package com.vulti.blood;

import android.app.PendingIntent;
import android.app.slice.Slice;
import android.app.slice.SliceSpec;
import android.content.Intent;
import android.credentials.ClearCredentialStateException;
import android.credentials.CreateCredentialException;
import android.credentials.GetCredentialException;
import android.graphics.drawable.Icon;
import android.net.Uri;
import android.os.CancellationSignal;
import android.os.OutcomeReceiver;
import android.service.credentials.BeginCreateCredentialRequest;
import android.service.credentials.BeginCreateCredentialResponse;
import android.service.credentials.BeginGetCredentialOption;
import android.service.credentials.BeginGetCredentialRequest;
import android.service.credentials.BeginGetCredentialResponse;
import android.service.credentials.CallingAppInfo;
import android.service.credentials.ClearCredentialStateRequest;
import android.service.credentials.CreateEntry;
import android.service.credentials.CredentialEntry;
import android.service.credentials.CredentialProviderService;

import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Passkeys for browsers through Android's Credential Manager, from Android 14 on (Passkeys.kt). Android asks here first and shows nothing: the answer is
 * out of a list without keys. Only what the person picks opens {@link PasskeyActivity}. The names and shapes below are those of AndroidX's
 * `credentials` 1.6.0, which Android's own sheet and the browsers read; the library itself is not needed for them.
 */
public final class Passkeys extends CredentialProviderService {
    static final String TYPE = "androidx.credentials.TYPE_PUBLIC_KEY_CREDENTIAL", ASKS = "androidx.credentials.BUNDLE_KEY_REQUEST_JSON", HASH = "androidx.credentials.BUNDLE_KEY_CLIENT_DATA_HASH";
    private static final String ENTRY = "androidx.credentials.provider.credentialEntry.SLICE_HINT_", NEW = "androidx.credentials.provider.createEntry.SLICE_HINT_";
    private static final AtomicInteger codes = new AtomicInteger(1);

    /** The page's origin, by the word of a browser that is what its name says; "": there is none. An app's own passkeys are not served. */
    static String origin(CallingAppInfo a) {
        if (a == null || a.getOrigin() == null || !Form.listed(a.getPackageName(), a.getSigningInfo())) return "";
        String o = a.getOrigin();
        while (o.endsWith("/")) o = o.substring(0, o.length() - 1);
        return o;
    }

    @Override public void onBeginGetCredential(BeginGetCredentialRequest r, CancellationSignal stop, OutcomeReceiver<BeginGetCredentialResponse, GetCredentialException> back) {
        Phone.beside(() -> {
            BeginGetCredentialResponse.Builder out = new BeginGetCredentialResponse.Builder();
            try {
                String origin = origin(r.getCallingAppInfo());
                if (!origin.isEmpty()) for (BeginGetCredentialOption o : r.getBeginGetCredentialOptions()) {
                    String asks = TYPE.equals(o.getType()) ? o.getCandidateQueryData().getString(ASKS) : null;
                    if (asks == null) continue;
                    String[] all = Phone.offered(this, origin, asks);
                    for (int i = 0; i + 3 <= all.length; i += 3) out.addCredentialEntry(new CredentialEntry(o, entry(o.getId(), all[i], all[i + 1].isEmpty() ? all[i + 2] : all[i + 1], all[i + 2])));
                }
            } catch (RuntimeException e) { /* nothing is offered */ }
            back.onResult(out.build());
        });
    }

    @Override public void onBeginCreateCredential(BeginCreateCredentialRequest r, CancellationSignal stop, OutcomeReceiver<BeginCreateCredentialResponse, CreateCredentialException> back) {
        Phone.beside(() -> {
            BeginCreateCredentialResponse.Builder out = new BeginCreateCredentialResponse.Builder();
            try {
                if (TYPE.equals(r.getType()) && !origin(r.getCallingAppInfo()).isEmpty()) { String[] is = Phone.serves(this, new Form()); if (is != null && !is[0].isEmpty()) out.addCreateEntry(new CreateEntry(making())); }
            } catch (RuntimeException e) { /* nothing is offered */ }
            back.onResult(out.build());
        });
    }

    @Override public void onClearCredentialState(ClearCredentialStateRequest r, CancellationSignal stop, OutcomeReceiver<Void, ClearCredentialStateException> back) { back.onResult(null); }

    /** Mutable: Android puts the whole request into it. */
    private PendingIntent opens(String id) {
        return PendingIntent.getActivity(this, codes.getAndIncrement(), new Intent(this, PasskeyActivity.class).putExtra(PasskeyActivity.PICKED, id), PendingIntent.FLAG_MUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }
    private Icon key() { return Icon.createWithResource(this, getResources().getIdentifier("symbol_person_badge_key_fill", "drawable", getPackageName())); }
    private static Slice.Builder text(Slice.Builder s, String hint, CharSequence t) { return s.addText(t, null, List.of(hint)); }

    /** `PublicKeyCredentialEntry.toSlice`. */
    private Slice entry(String option, String id, String user, String site) {
        Slice.Builder s = new Slice.Builder(Uri.EMPTY, new SliceSpec(TYPE, 1));
        text(s, ENTRY + "OPTION_ID", option);
        text(s, ENTRY + "DEDUPLICATION_ID", user);
        text(s, ENTRY + "IS_DEFAULT_ICON_PREFERRED", "false");
        text(s, ENTRY + "AFFILIATED_DOMAIN", null);
        text(s, ENTRY + "TYPE_DISPLAY_NAME", site);
        text(s, ENTRY + "USER_NAME", user);
        text(s, ENTRY + "CREDENTIAL_TYPE_DISPLAY_NAME", Phone.words(this, "Passkey")[0]);
        text(s, ENTRY + "AUTO_ALLOWED", "false");
        s.addIcon(key(), null, List.of(ENTRY + "PROFILE_ICON"));
        s.addAction(opens(id), new Slice.Builder(s).addHints(List.of(ENTRY + "PENDING_INTENT")).build(), null);
        return s.build();
    }
    /** `CreateEntry.toSlice`. */
    private Slice making() {
        Slice.Builder s = new Slice.Builder(Uri.EMPTY, new SliceSpec("CreateEntry", 1));
        text(s, NEW + "USER_PROVIDER_ACCOUNT_NAME", getApplicationInfo().loadLabel(getPackageManager()).toString());
        text(s, NEW + "NOTE", Phone.words(this, "Save in Vulti")[0]);
        s.addAction(opens(""), new Slice.Builder(s).addHints(List.of(NEW + "PENDING_INTENT")).build(), null);
        text(s, NEW + "AUTO_SELECT_ALLOWED", "false");
        return s.build();
    }
}
