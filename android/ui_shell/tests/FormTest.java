package com.vulti.blood;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/** What the app's own tests ask of AutofillPolicy.kt (android/engine-test/Units.kt, AppFillTests.kt), asked of Form.java, on any JVM. */
public final class FormTest {
    static int good, bad;
    static void is(String what, Object got, Object want) { if (java.util.Objects.equals(got, want)) good++; else { bad++; System.out.println("FAIL " + what + ": " + got + ", not " + want); } }
    static List<String[]> at(String... two) { String[][] a = new String[two.length / 2][]; for (int i = 0; i < a.length; i++) a[i] = new String[] {two[2 * i], two[2 * i + 1]}; return Arrays.asList(a); }
    static String[] on(String domain, String scheme, boolean web) { return new String[] {domain, scheme, web ? "web" : null}; }

    public static void main(String[] x) {
        is("the top document's site", Form.site(at("accounts.bank.com", "https", "ads.example", "https")), "accounts.bank.com");
        is("no scheme said", Form.site(at("bank.com", null)), "bank.com");
        is("http", Form.site(at("bank.com", "http")), "");
        is("http on this phone", Form.site(at("localhost", "http")), "localhost");
        is("no page", Form.site(Collections.emptyList()), "");
        is("an empty one first", Form.site(at("", "https", "bank.com", "https")), "bank.com");
        is("a file", Form.site(at("bank.com", "file")), "");
        is("no other browser", Form.BROWSERS.containsKey("org.chromium.chrome"), false);
        is("browsers", Form.BROWSERS.size(), 5);

        for (String w : new String[] {"vcode vcode verification code", "mfa_input"}) is(w, Form.codeWords(w, false), true);
        is("a brief code", Form.codeWords("code enter the code", true), true);
        for (String w : new String[] {"promo code", "verify password", "footprint"}) is(w, Form.codeWords(w, false), false);
        for (String w : new String[] {"backup code", "email"}) is(w, Form.codeWords(w, true), false);
        for (String w : new String[] {"login email", "j_username", "tel phone"}) is(w, Form.userWords(w), true);
        for (String w : new String[] {"search q", "hotel city"}) is(w, Form.userWords(w), false);

        String[] own = on(null, "https", false);
        is("an app's own fields", Form.page(Arrays.asList(own, own)), "");
        is("one page", Form.page(Arrays.asList(on("accounts.shop.example", "https", true), on("shop.example", "https", true))), "accounts.shop.example,shop.example");
        is("half on a page", Form.page(Arrays.asList(on("shop.example", "https", true), own)), null);
        is("the other half", Form.page(Arrays.asList(own, on("shop.example", "https", true))), null);
        is("a page by http", Form.page(Arrays.asList(on("shop.example", "http", true), own)), null);
        is("a page that names no site", Form.page(Arrays.asList(on(null, "https", true), own)), null);
        is("no field", Form.page(Collections.emptyList()), null);
        System.out.println(good + " good, " + bad + " bad");
        System.exit(bad == 0 && good == 29 ? 0 : 1);
    }
}
