package test.clip;
/** FOR THE TEST ALONE: puts the words it is started with on the clipboard, as another app would. */
public final class Put extends android.app.Activity {
    @Override public void onWindowFocusChanged(boolean on) {
        if (!on) return;
        getSystemService(android.content.ClipboardManager.class).setPrimaryClip(android.content.ClipData.newPlainText("", getIntent().getStringExtra("text")));
        android.util.Log.i("CLIP", "put"); finish();
    }
}
