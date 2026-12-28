package com.vulti.blood;

import android.content.Intent;
import android.credentials.CreateCredentialException;
import android.credentials.CreateCredentialResponse;
import android.credentials.Credential;
import android.credentials.CredentialOption;
import android.credentials.GetCredentialException;
import android.credentials.GetCredentialResponse;
import android.os.Bundle;
import android.service.credentials.CreateCredentialRequest;
import android.service.credentials.CredentialProviderService;
import android.service.credentials.GetCredentialRequest;
import android.util.Base64;

/** A passkey that was picked, or is to be saved: one check of the person, and the answer to the browser. From Android 14 on. */
public final class PasskeyActivity extends FillActivity {
    static final String PICKED = "picked";
    private boolean makes;

    private static String hash(Bundle b) { byte[] h = b.getByteArray(Passkeys.HASH); return h == null ? "" : Base64.encodeToString(h, Base64.URL_SAFE | Base64.NO_WRAP | Base64.NO_PADDING); }

    @Override String[] asks() {
        CreateCredentialRequest c = getIntent().getParcelableExtra(CredentialProviderService.EXTRA_CREATE_CREDENTIAL_REQUEST, CreateCredentialRequest.class);
        if (c != null) {
            makes = true;
            String asks = Passkeys.TYPE.equals(c.getType()) ? c.getData().getString(Passkeys.ASKS) : null;
            return asks == null ? null : new String[] {"make", Passkeys.origin(c.getCallingAppInfo()), asks, hash(c.getData()), ""};
        }
        GetCredentialRequest g = getIntent().getParcelableExtra(CredentialProviderService.EXTRA_GET_CREDENTIAL_REQUEST, GetCredentialRequest.class);
        String picked = getIntent().getStringExtra(PICKED);
        if (g != null && picked != null) for (CredentialOption o : g.getCredentialOptions()) {
            String asks = Passkeys.TYPE.equals(o.getType()) ? o.getCredentialRetrievalData().getString(Passkeys.ASKS) : null;
            if (asks != null) return new String[] {"sign", Passkeys.origin(g.getCallingAppInfo()), asks, hash(o.getCredentialRetrievalData()), picked};
        }
        return null;
    }

    /** `P` and the answer; `0`, the person's no; else there is none. A refused page ends here too: Blood opens no sheet for it. */
    @Override void over(String[] a) {
        if (isFinishing()) return;
        Intent i = new Intent();
        Bundle b = new Bundle();
        if (a.length == 2 && a[0].equals("P")) {
            if (makes) { b.putString("androidx.credentials.BUNDLE_KEY_REGISTRATION_RESPONSE_JSON", a[1]); i.putExtra(CredentialProviderService.EXTRA_CREATE_CREDENTIAL_RESPONSE, new CreateCredentialResponse(b)); }
            else { b.putString("androidx.credentials.BUNDLE_KEY_AUTHENTICATION_RESPONSE_JSON", a[1]); i.putExtra(CredentialProviderService.EXTRA_GET_CREDENTIAL_RESPONSE, new GetCredentialResponse(new Credential(Passkeys.TYPE, b))); }
        } else {
            boolean no = a.length > 0 && a[0].equals("0");
            if (makes) i.putExtra(CredentialProviderService.EXTRA_CREATE_CREDENTIAL_EXCEPTION, new CreateCredentialException(no ? CreateCredentialException.TYPE_USER_CANCELED : CreateCredentialException.TYPE_UNKNOWN));
            else i.putExtra(CredentialProviderService.EXTRA_GET_CREDENTIAL_EXCEPTION, new GetCredentialException(no ? GetCredentialException.TYPE_USER_CANCELED : GetCredentialException.TYPE_NO_CREDENTIAL));
        }
        setResult(RESULT_OK, i);
        finish();
    }
}
