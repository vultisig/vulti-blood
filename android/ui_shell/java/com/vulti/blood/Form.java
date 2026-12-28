package com.vulti.blood;

import android.app.assist.AssistStructure;
import android.app.assist.AssistStructure.ViewNode;
import android.content.Context;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.content.pm.SigningInfo;
import android.text.InputType;
import android.util.Pair;
import android.view.View;
import android.view.autofill.AutofillId;
import android.view.autofill.AutofillValue;

import java.net.IDN;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * What a form looks like to Vulti, and whose it is: the app's Autofill.kt (FormParser), AutofillPolicy.kt, AppIdentity.kt and
 * PasskeyOrigins. A browser is known by its name and its certificate, and its word for the page's site is taken; any other app is served
 * as an app, and what it says of a page only narrows what it gets.
 */
final class Form {
    /** Browsers whose word for a site is taken, and the certificate each must have (res/raw/privileged_browsers.json). */
    static final Map<String, Set<String>> BROWSERS = Map.of(
        "app.vanadium.browser", Set.of("c6adb8b83c6d4c17d292afde56fd488a51d316ff8f2c11c5410223bff8a7dbb3"),
        "com.android.chrome", Set.of("f0fd6c5b410f25cb25c3b53346c8972fae30f8ee7411df910480ad6b2d60db83"),
        "com.chrome.beta", Set.of("da633d34b69e63ae2103b49d53ce052fc5f7f3c53aab94fdc2a208bdfd14249c", "3d7a1223019aa39d9ea0e3436ab7c0896bfb4fb679f4de5fe7c23f326c8f994a"),
        "com.brave.browser", Set.of("9c2db70513515fdbfbbc585b3edf3d7123d4dc67c94ffd306361c1d79bbf18ac"),
        "org.mozilla.firefox", Set.of("a78b62a5165b4494b2fead9e76a280d22d937fee6251aece599446b2ea319b04"));
    /** Android's own screens, whose passwords are no site's. */
    private static final Set<String> NOT_APPS = Set.of("android", "com.android.systemui", "com.android.settings");

    /** The page's site, of a browser; "": none, or an app. */
    String site = "";
    /** Of an app: its package, its name, its certificates and those it had before, with commas between. "": it is served as none. */
    String app = "", label = "", signers = "", past = "";
    /** The host whose page the app shows; several, where it shows parts of more. */
    String page = "";
    List<AutofillId> user = new ArrayList<>(), password = new ArrayList<>(), code = new ArrayList<>(), boxes = new ArrayList<>();
    /** What was typed, to save. */
    String typedUser = "", typedPassword = "";
    /** A card's fields by their kind (NUMBER and the rest). */
    final Map<Integer, List<ViewNode>> cards = new HashMap<>();
    /** It asks for a card's number, and for no password. */
    boolean card() { return cards.containsKey(NUMBER) && password.isEmpty(); }
    AutofillId[] cardIds() { List<AutofillId> all = new ArrayList<>(); for (List<ViewNode> l : cards.values()) for (ViewNode n : l) all.add(n.getAutofillId()); return all.toArray(new AutofillId[0]); }
    private boolean hinted;

    /** An app that no site is linked to is offered a login on a sign-in form only: many have a field for an address or a code. */
    boolean signIn() { return !app.isEmpty() && (!password.isEmpty() || (hinted && !user.isEmpty())); }
    AutofillId[] ids() { List<AutofillId> all = new ArrayList<>(user); all.addAll(password); all.addAll(code); all.addAll(boxes); return all.toArray(new AutofillId[0]); }
    /** As `Sheet.open` reads it. */
    String takes() { return (user.isEmpty() ? "" : "u") + (password.isEmpty() ? "" : "p") + (code.isEmpty() ? "" : "c") + "/" + boxes.size(); }

    static Form of(Context c, AssistStructure s) {
        Form f = new Form();
        List<String[]> domains = new ArrayList<>();
        List<ViewNode> order = new ArrayList<>(), text = new ArrayList<>(), passwords = new ArrayList<>(), users = new ArrayList<>(), codes = new ArrayList<>();
        Map<AutofillId, String[]> places = new HashMap<>();
        for (int i = 0; i < s.getWindowNodeCount(); i++) f.visit(s.getWindowNodeAt(i).getRootViewNode(), null, null, domains, order, text, passwords, users, codes, places);

        // A row of one-character boxes: a code, a digit each.
        List<ViewNode> ones = new ArrayList<>();
        for (ViewNode n : text) if (most(n) == 1) ones.add(n);
        if (ones.size() < 4 || ones.size() > 8) ones.clear();
        text.removeAll(ones);
        // The user name: a field that is marked as one, else the last text before the first password; with no password and no code, one whose words say so.
        ViewNode who = users.isEmpty() ? null : users.get(0);
        if (who == null && !passwords.isEmpty()) { int at = order.indexOf(passwords.get(0)); for (ViewNode n : text) if (order.indexOf(n) < at) who = n; }
        else if (who == null && codes.isEmpty() && ones.isEmpty()) for (ViewNode n : text) if (userWords(words(n))) { who = n; break; }

        if (who != null) { f.user.add(who.getAutofillId()); f.typedUser = typed(who); f.hinted = who.getAutofillHints() != null && who.getAutofillHints().length > 0; }
        for (ViewNode n : passwords) { f.password.add(n.getAutofillId()); if (f.typedPassword.isEmpty()) f.typedPassword = typed(n); }
        for (ViewNode n : codes) f.code.add(n.getAutofillId());
        for (ViewNode n : ones) f.boxes.add(n.getAutofillId());

        String name = s.getActivityComponent() == null ? null : s.getActivityComponent().getPackageName();
        if (name == null) return f;
        if (BROWSERS.containsKey(name)) { if (listed(c, name)) f.site = site(domains); return f; }
        String page = page(f.ids(), places);
        if (page != null) f.identify(c, name, page);
        return f;
    }

    private void visit(ViewNode n, String domain, String scheme, List<String[]> domains, List<ViewNode> order, List<ViewNode> text, List<ViewNode> passwords, List<ViewNode> users, List<ViewNode> codes, Map<AutofillId, String[]> places) {
        order.add(n);
        if (n.getWebDomain() != null) domains.add(new String[] {n.getWebDomain(), n.getWebScheme()});
        if (n.getWebDomain() != null && !n.getWebDomain().isBlank()) { domain = n.getWebDomain(); scheme = n.getWebScheme(); }
        if (n.getAutofillId() != null) {
            places.put(n.getAutofillId(), new String[] {domain, scheme, n.getHtmlInfo() == null ? null : "web"});
            if (n.getVisibility() == View.VISIBLE) {
                // A card's fields first, of any kind: the name of a security code reads like a code's.
                int card = card(n);
                if (card != 0) cards.computeIfAbsent(card, k -> new ArrayList<>()).add(n);
                else if (n.getAutofillType() == View.AUTOFILL_TYPE_TEXT) (isCode(n) ? codes : isPassword(n) ? passwords : isUser(n) ? users : text).add(n);
            }
        }
        for (int i = 0; i < n.getChildCount(); i++) visit(n.getChildAt(i), domain, scheme, domains, order, text, passwords, users, codes, places);
    }

    private static String typed(ViewNode n) { return n.getAutofillValue() != null && n.getAutofillValue().isText() ? n.getAutofillValue().getTextValue().toString() : ""; }

    // ------------------------------------------------------------- the kind of a field

    private static final Pattern USER = Pattern.compile("user|email|e-mail|login|phone|mobile|(^|[^a-z])tel");
    private static final Pattern NO_CODE = Pattern.compile("password|passwort|backup|recovery"), CODE_ANY = Pattern.compile("code|token");
    private static final Pattern CODE = Pattern.compile("(^|[^a-z])(otp|totp|mfa|2fa|one.?time|onetime|passcode)|verif|auth.?code|security.?code|token.?code|two.?factor|2.?step");
    private static final Set<String> CODES = Set.of("2faappotpcode", "smsotpcode", "one-time-code", "otp");

    private static String low(CharSequence s) { return s == null ? "" : s.toString().toLowerCase(Locale.ROOT); }
    private static List<Pair<String, String>> html(ViewNode n) { return n.getHtmlInfo() == null || n.getHtmlInfo().getAttributes() == null ? List.of() : n.getHtmlInfo().getAttributes(); }
    private static List<String> hints(ViewNode n) {
        List<String> out = new ArrayList<>();
        if (n.getAutofillHints() != null) for (String h : n.getAutofillHints()) out.add(low(h));
        for (Pair<String, String> a : html(n)) if (Set.of("autocomplete", "type", "name").contains(low(a.first))) out.add(low(a.second));
        return out;
    }
    /** Its name, its id and the browser's label for it. */
    private static String words(ViewNode n) {
        StringBuilder out = new StringBuilder(low(n.getIdEntry())).append(' ').append(low(n.getHint()));
        for (Pair<String, String> a : html(n)) if (Set.of("id", "name", "label").contains(low(a.first))) out.append(' ').append(low(a.second));
        return out.toString().trim();
    }
    private static int most(ViewNode n) {
        for (Pair<String, String> a : html(n)) if (low(a.first).equals("maxlength")) try { return Integer.parseInt(a.second); } catch (NumberFormatException e) { break; }
        return n.getMaxTextLength() > 0 ? n.getMaxTextLength() : -1;
    }
    private static boolean isCode(ViewNode n) {
        List<String> h = hints(n);
        for (String x : h) if (CODES.contains(x)) return true;
        return codeWords(words(n), (most(n) >= 4 && most(n) <= 10) || h.contains("tel") || h.contains("number"));
    }
    /** "code" or "token" alone counts on a field that is brief. */
    static boolean codeWords(String w, boolean brief) { return !NO_CODE.matcher(w).find() && (CODE.matcher(w).find() || (brief && CODE_ANY.matcher(w).find())); }
    static boolean userWords(String w) { return USER.matcher(w).find(); }
    private static boolean isPassword(ViewNode n) {
        for (String x : hints(n)) if (x.contains("password")) return true;
        int kind = n.getInputType() & InputType.TYPE_MASK_CLASS, way = n.getInputType() & InputType.TYPE_MASK_VARIATION;
        return (kind == InputType.TYPE_CLASS_TEXT && (way == InputType.TYPE_TEXT_VARIATION_PASSWORD || way == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD || way == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD))
            || (kind == InputType.TYPE_CLASS_NUMBER && way == InputType.TYPE_NUMBER_VARIATION_PASSWORD);
    }
    private static boolean isUser(ViewNode n) {
        for (String x : hints(n)) if (x.equals("username") || x.equals("emailaddress") || x.equals("email")) return true;
        int way = n.getInputType() & InputType.TYPE_MASK_VARIATION;
        return (n.getInputType() & InputType.TYPE_MASK_CLASS) == InputType.TYPE_CLASS_TEXT && (way == InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS || way == InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS);
    }

    // A card's fields (CardFill.kt).
    static final int NUMBER = 1, CVV = 2, MONTH = 3, YEAR = 4, EXPIRY = 5, HOLDER = 6;
    private static final Object[][] BY_HINT = {{"creditcardnumber", NUMBER}, {"cc-number", NUMBER}, {"creditcardsecuritycode", CVV}, {"cc-csc", CVV}, {"creditcardexpirationmonth", MONTH}, {"cc-exp-month", MONTH},
        {"creditcardexpirationyear", YEAR}, {"cc-exp-year", YEAR}, {"creditcardexpirationdate", EXPIRY}, {"cc-exp", EXPIRY}, {"cc-name", HOLDER}, {"creditcardholdername", HOLDER}};
    private static final Object[][] BY_NAME = {{Pattern.compile("card.?num|cc.?num|ccnumber|cardno"), NUMBER},
        {Pattern.compile("(^|[^a-z])(cvv|cvc|cvn|csc|cvv2|cid)([^a-z]|$)|card.?(security|verification)|card.?code|security.?code"), CVV},
        {Pattern.compile("(exp|expiry|expiration)[^a-z]?(date)?[^a-z]?(month|mm)|cc.?month|card.?month"), MONTH}, {Pattern.compile("(exp|expiry|expiration)[^a-z]?(date)?[^a-z]?(year|yy)|cc.?year|card.?year"), YEAR},
        {Pattern.compile("cc.?exp|card.?exp|expiry.?date|expiration.?date|exp.?date"), EXPIRY}, {Pattern.compile("card.?holder|name.?on.?card|cc.?name|holder.?name"), HOLDER}};
    static int card(ViewNode n) {
        List<String> h = new ArrayList<>(), names = new ArrayList<>();
        if (n.getAutofillHints() != null) for (String x : n.getAutofillHints()) h.add(low(x));
        if (n.getIdEntry() != null) names.add(low(n.getIdEntry()));
        for (Pair<String, String> a : html(n)) {
            if (low(a.first).equals("autocomplete")) h.addAll(Arrays.asList(low(a.second).split(" ")));
            if (low(a.first).equals("id") || low(a.first).equals("name")) names.add(low(a.second));
        }
        for (Object[] x : BY_HINT) if (h.contains(x[0])) return (Integer) x[1];
        for (Object[] x : BY_NAME) for (String s : names) if (((Pattern) x[0]).matcher(s).find()) return (Integer) x[1];
        return 0;
    }

    private static final Pattern EXPIRY_IS = Pattern.compile("^\\s*(\\d{1,2})\\s*[/\\-. ]?\\s*(\\d{2}|\\d{4})\\s*$");
    /** Month and year of two digits out of "MM/YY", "MM/YYYY", "MM-YY" or "MMYY"; null: it is none. */
    static int[] monthYear(String t) {
        java.util.regex.Matcher m = EXPIRY_IS.matcher(t);
        if (!m.find()) return null;
        int month = Integer.parseInt(m.group(1));
        return month >= 1 && month <= 12 ? new int[] {month, Integer.parseInt(m.group(2)) % 100} : null;
    }
    /** Which choice of a list says it; -1: none. `month` or `year`: 0 where it is not about one. */
    static int choice(CharSequence[] all, String text, int month, int year) {
        for (int i = 0; all != null && i < all.length; i++) {
            String o = all[i].toString().trim();
            int n = o.matches("\\d{1,9}") ? Integer.parseInt(o) : -1;
            if (o.equals(text) || (month > 0 && n == month) || (year > 0 && n >= 0 && n % 100 == year && (o.length() == 2 || o.length() == 4)) || (month > 0 && o.startsWith(String.format("%02d", month)))) return i;
        }
        return -1;
    }
    private static AutofillValue value(ViewNode n, String text, int month, int year) {
        switch (n.getAutofillType()) {
            case View.AUTOFILL_TYPE_TEXT: return AutofillValue.forText(text);
            case View.AUTOFILL_TYPE_LIST: { int i = choice(n.getAutofillOptions(), text, month, year); return i < 0 ? null : AutofillValue.forList(i); }
            case View.AUTOFILL_TYPE_DATE: {
                if (month == 0 || year == 0) return null;
                java.util.Calendar c = java.util.Calendar.getInstance();
                c.clear();
                c.set(2000 + year, month - 1, 1);
                return AutofillValue.forDate(c.getTimeInMillis());
            }
            default: return null;
        }
    }
    /** What one card puts in these fields. */
    Map<AutofillId, AutofillValue> with(String number, String expiry, String cvv, String holder) {
        Map<AutofillId, AutofillValue> out = new java.util.LinkedHashMap<>();
        int[] my = monthYear(expiry);
        int m = my == null ? 0 : my[0], y = my == null ? 0 : my[1];
        for (Map.Entry<Integer, List<ViewNode>> e : cards.entrySet()) for (ViewNode n : e.getValue()) {
            AutofillValue v = null;
            switch (e.getKey()) {
                case NUMBER: if (!number.isEmpty()) v = value(n, number, 0, 0); break;
                case CVV: if (!cvv.isBlank()) v = value(n, cvv.trim(), 0, 0); break;
                case HOLDER: if (!holder.isBlank()) v = value(n, holder.trim(), 0, 0); break;
                case EXPIRY: if (my != null) v = value(n, String.format("%02d/%02d", m, y), m, y); break;
                case MONTH: if (my != null) v = value(n, String.format("%02d", m), m, 0); break;
                case YEAR: if (my != null) v = value(n, most(n) >= 1 && most(n) <= 3 ? String.format("%02d", y) : String.valueOf(2000 + y), 0, y); break;
                default:
            }
            if (v != null) out.put(n.getAutofillId(), v);
        }
        return out;
    }

    // ------------------------------------------------------------- whose it is

    /** The host of a domain; null: it is none. What a site's logins are found by is Blood's to say. */
    private static String host(String domain) {
        String d = domain.trim();
        if (d.endsWith(".")) d = d.substring(0, d.length() - 1);
        if (d.isEmpty() || d.contains("/") || d.contains("@") || d.contains(" ")) return null;
        try { return IDN.toASCII(d, IDN.ALLOW_UNASSIGNED).toLowerCase(Locale.ROOT); } catch (IllegalArgumentException e) { return null; }
    }
    /** Of the first view that names one, the top document: https, or http on this very phone. "": none. */
    static String site(List<String[]> domains) {
        for (String[] d : domains) {
            if (d[0].isBlank()) continue;
            String h = host(d[0]);
            if (h == null) return "";
            boolean here = h.equals("localhost") || h.equals("127.0.0.1"), plain = "http".equalsIgnoreCase(d[1]);
            return d[1] == null || d[1].equalsIgnoreCase("https") || (plain && here) ? h : "";
        }
        return "";
    }
    /** "": the fields are the app's own. The hosts they are on, with commas between: Blood sees whether that is one site. Null: not served. */
    private static String page(AutofillId[] ids, Map<AutofillId, String[]> places) { List<String[]> all = new ArrayList<>(); for (AutofillId id : ids) all.add(places.get(id)); return page(all); }
    static String page(List<String[]> all) {
        String at = null;
        for (String[] p : all) {
            String here = "";
            if (p[0] == null || p[0].isBlank()) { if (p[2] != null) return null; }
            else { if (p[1] != null && !p[1].equalsIgnoreCase("https")) return null; here = host(p[0]); if (here == null) return null; }
            if (at != null && at.isEmpty() != here.isEmpty()) return null;
            if (at == null) at = here; else if (!Arrays.asList(at.split(",")).contains(here)) at += "," + here;
        }
        return at;
    }

    private void identify(Context c, String name, String shown) {
        if (name.equals(c.getPackageName()) || NOT_APPS.contains(name)) return;
        try {
            PackageManager pm = c.getPackageManager();
            PackageInfo info = pm.getPackageInfo(name, PackageManager.GET_SIGNING_CERTIFICATES);
            SigningInfo s = info.signingInfo;
            if (s == null) return;
            List<String> now = new ArrayList<>(), before = new ArrayList<>();
            if (s.hasMultipleSigners()) for (Signature x : s.getApkContentsSigners()) now.add(sha(x));
            else { Signature[] all = s.getSigningCertificateHistory(); for (int i = 0; i < all.length; i++) (i == all.length - 1 ? now : before).add(sha(all[i])); }
            if (now.isEmpty()) return;
            String said = info.applicationInfo == null ? "" : info.applicationInfo.loadLabel(pm).toString().trim();
            label = said.isEmpty() ? name : said.substring(0, Math.min(40, said.length()));
            signers = String.join(",", now);
            past = String.join(",", before);
            app = name;
            page = shown;
        } catch (Exception e) { /* it is not there */ }
    }

    /** Every certificate of it is on the list where it has several at once; else one it has or had. */
    static boolean listed(Context c, String name) {
        try { return listed(name, c.getPackageManager().getPackageInfo(name, PackageManager.GET_SIGNING_CERTIFICATES).signingInfo); } catch (Exception e) { return false; }
    }
    static boolean listed(String name, SigningInfo s) {
        Set<String> right = BROWSERS.get(name);
        try {
            if (right == null || s == null) return false;
            if (s.hasMultipleSigners()) { for (Signature x : s.getApkContentsSigners()) if (!right.contains(sha(x))) return false; return true; }
            for (Signature x : s.getSigningCertificateHistory()) if (right.contains(sha(x))) return true;
            return false;
        } catch (Exception e) { return false; }
    }
    private static String sha(Signature s) throws Exception {
        StringBuilder out = new StringBuilder();
        for (byte b : MessageDigest.getInstance("SHA-256").digest(s.toByteArray())) out.append(String.format("%02x", b & 255));
        return out.toString();
    }
}
