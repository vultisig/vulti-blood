package com.vulti.blood;

import android.app.Activity;
import android.content.Intent;
import android.content.res.Configuration;
import android.os.Bundle;
import android.view.KeyEvent;
import android.view.View;
import android.view.WindowManager;

import java.nio.charset.StandardCharsets;

import org.bloodlang.ui.BloodView;

/** The one screen there is: Blood draws all of it. EXPERIMENT, for test vaults alone. */
public final class Main extends Activity {
    /** Between onStart and onStop. */
    volatile boolean shown;
    volatile long displayTurn;
    /** Blood's view, and the camera's picture over it. */
    android.widget.FrameLayout over;
    private Runnable leave;

    @Override protected void onCreate(Bundle state) {
        empty(state);
        super.onCreate(state);
        // A build that takes the released app's place shows nothing of a vault in a screenshot or among the recent apps, as that one's MainActivity.
        if (!Phone.pictured(this))
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        // The app switcher's picture would stay when the vault is locked. Screenshots are not touched by it.
        if (android.os.Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(false);
        getWindow().setDecorFitsSystemWindows(false);
        getWindow().setStatusBarColor(0);
        getWindow().setNavigationBarColor(0);
        Phone.begin(this);
        Phone.load();
        BloodView view = new BloodView(this, BloodView.Blending.SRGB);
        view.growWhole();
        Phone.protectReader(view);
        view.setId(1);
        boolean dark = (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        view.setInitialSnapshot((Place.files(this).getPath() + "\n" + getResources().getConfiguration().getLocales().toLanguageTags()
                + "\n" + (dark ? "dark" : "light")).getBytes(StandardCharsets.UTF_8));
        view.setDarkStatusBarIcons(!dark);
        over = new android.widget.FrameLayout(this);
        over.addView(view);
        // Vulti's own fields are nobody's to fill, Vulti's AutoFill among them.
        over.setImportantForAutofill(android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
        // onStart can precede attachment. BloodView queues its open before
        // Android calls this listener, so a handoff follows open on its worker.
        view.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener() {
            @Override public void onViewAttachedToWindow(View v) { deliver(); }
            @Override public void onViewDetachedFromWindow(View v) {}
        });
        setContentView(over);
        Phone.shows(view);
        takes(getIntent());
    }

    /**
     * What the screen said when it went: this app needs none of it, and another app that was in this one's place may have put things in that this one cannot read.
     * Android 12 reads all at the first touch and throws then; after that nothing unread is left.
     */
    static void empty(Bundle state) {
        for (int i = 0; state != null && i < 2; i++) try { state.clear(); return; } catch (RuntimeException e) { /* once more */ }
    }

    @Override public void onConfigurationChanged(Configuration config) {
        super.onConfigurationChanged(config);
        Phone.appearance(findViewById(1), FillActivity.dark(this));
        if (overPicture) { overPicture = false; overPicture(true); }
    }

    // Runs after Android and the focused view have declined the shortcut.
    @Override public boolean onKeyShortcut(int key, KeyEvent event) {
        if (super.onKeyShortcut(key, event)) return true;
        return key == KeyEvent.KEYCODE_F && event.getAction() == KeyEvent.ACTION_DOWN &&
                event.getRepeatCount() == 0 && !event.isCanceled() &&
                (event.hasModifiers(KeyEvent.META_CTRL_ON) || event.hasModifiers(KeyEvent.META_META_ON)) &&
                shown && Phone.hosts(this) && hasWindowFocus() && !isFinishing() && !isDestroyed() && Phone.tell(Phone.FIND);
    }

    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); takes(i); }
    /** Something came for the app: from here, or a code's link that any app may open. Another app may say `handed` too, and then nothing waits. */
    private void takes(Intent i) {
        if (i == null) return;
        if (i.getBooleanExtra(Reminder.FROM, false)) { i.removeExtra(Reminder.FROM); plain = false; }
        if (Intent.ACTION_VIEW.equals(i.getAction()) || i.getBooleanExtra("handed", false)) plain = false;
        android.net.Uri u = Intent.ACTION_VIEW.equals(i.getAction()) ? i.getData() : null;
        if (u != null) { i.setData(null); Phone.hand("link", u.toString()); } else if (i.getBooleanExtra("handed", false)) i.removeExtra("handed"); else return;
        wants = true;
        deliver();
    }
    /** It was opened by a person who meant the app itself, and by nothing that was handed to it, or a notice: then a watch may be called before Unlock is pressed. */
    static volatile boolean plain = true;
    private boolean wants;
    private void deliver() {
        if (shown && wants && Phone.tell(Phone.HANDS)) wants = false;
    }

    @Override protected void onStart() { super.onStart(); shown = true; Phone.tell(Phone.SHOWN); deliver(); }

    /** An app that is left stays open for a quarter of an hour, or until the phone is locked (Guard); Blood knows what it is in the middle of. Under a picker or a question of Android's that the app itself opened the page stays as it is. */
    @Override protected void onStop() {
        plain = true;
        shown = false;
        displayTurn++;
        awake(false);
        Eye.stop(this);
        if (!isChangingConfigurations()) Phone.tell(leave != null || Phone.picking(this) ? Phone.COVERED : Phone.HIDDEN);
        super.onStop();
    }

    /** Before Android 13 there is no switch for the picture that Android takes for its list of apps: a plain page lies over ours before it is taken, over its sheets too. Not
     * under a question or a picker that the app itself opened: that page is still looked at. */
    private View cover;
    private void covered(boolean on) {
        if (android.os.Build.VERSION.SDK_INT >= 33) return;
        if (on && cover == null) { cover = new View(this); cover.setBackgroundColor(FillActivity.dark(this) ? 0xff120d08 : 0xfffff8f4); over.addView(cover); }
        if (!on && cover != null) { over.removeView(cover); cover = null; }
    }
    @Override protected void onPause() { covered(leave == null && !Phone.picking(this)); super.onPause(); }
    @Override protected void onResume() { super.onResume(); covered(false); }

    /** The app switcher shows the live window until the app is left, and `onStop` is too late for it: what is uncovered of a secret is covered as the window loses the
     * focus. Not by the toolkit's word of it, which a finger that begins to scroll sends too. */
    @Override public void onWindowFocusChanged(boolean on) { super.onWindowFocusChanged(on); if (!on) Phone.tell(Phone.UNFOCUSED); }

    @Override protected void onDestroy() { Phone.end(this); super.onDestroy(); }

    @Override protected void onActivityResult(int code, int result, Intent i) { super.onActivityResult(code, result, i); Phone.back(this, code, result, i); }

    /** While the person may be at another device: the screen stays on. */
    void awake(boolean on) {
        if (on) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    }

    private boolean overPicture;
    /** The camera's picture lies under Android's bars, or no more: their signs are white meanwhile, and the app's own after. */
    void overPicture(boolean on) {
        if (on == overPicture) return;
        overPicture = on;
        BloodView v = findViewById(1);
        if (v != null) v.setDarkStatusBarIcons(!on && !FillActivity.dark(this));
    }

    boolean cameraVisible() { return shown && leave == null && !isFinishing() && !isDestroyed(); }

    /** `then` once the person has said whether the camera may be used, now or before. While Android asks, the app does not lock. */
    boolean leaveForCamera(Runnable then) {
        if (checkSelfPermission("android.permission.CAMERA") == android.content.pm.PackageManager.PERMISSION_GRANTED) { then.run(); return true; }
        return leaveFor(then, 2, "android.permission.CAMERA");
    }
    /** Android's question for `what`; `then` after the answer. False: it could not be asked. */
    private boolean leaveFor(Runnable then, int code, String... what) {
        leave = then;
        try {
            requestPermissions(what, code);
            return true;
        } catch (RuntimeException e) {
            // No callback will arrive. Do not leave onStop waiting for it.
            leave = null;
            return false;
        }
    }
    /** "Nearby devices", for a watch that is being added (Wrist). */
    boolean askNearby() {
        return cameraVisible() && leaveFor(Wrist::answered, Wrist.ASKED, "android.permission.BLUETOOTH_ADVERTISE", "android.permission.BLUETOOTH_CONNECT");
    }
    @Override public void onRequestPermissionsResult(int code, String[] what, int[] said) {
        super.onRequestPermissionsResult(code, what, said);
        Runnable then = leave;
        if (code != 2 && code != Wrist.ASKED) return;
        leave = null;
        if (then != null) then.run();
    }

    /** Report dispatch only. The person may still decline the Android 13+ prompt. */
    boolean askToNotify() {
        if (!shown || leave != null || isFinishing() || isDestroyed()) return false;
        try {
            requestPermissions(new String[] {"android.permission.POST_NOTIFICATIONS"}, 1);
            return true;
        } catch (RuntimeException e) { return false; }
    }
}
