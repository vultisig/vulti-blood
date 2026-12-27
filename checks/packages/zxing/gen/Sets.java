// The character sets a code can name (ZXing's CharacterSetECI), as this Java
// knows them: for tables.py.
import java.nio.charset.*;
import java.util.*;

public class Sets {
    static final String[] NAMES = {"Cp437", "ISO8859_1", "ISO8859_2", "ISO8859_3", "ISO8859_4", "ISO8859_5", "ISO8859_6", "ISO8859_7", "ISO8859_8", "ISO8859_9",
        "ISO8859_10", "ISO8859_11", "ISO8859_13", "ISO8859_14", "ISO8859_15", "ISO8859_16", "SJIS", "Cp1250", "Cp1251", "Cp1252", "Cp1256", "UnicodeBigUnmarked", "UTF8", "ASCII", "Big5", "GB18030", "EUC_KR", "GB2312"};
    public static void main(String[] a) {
        for (String n : NAMES) {
            if (!Charset.isSupported(n)) { System.out.println(n + " NO"); continue; }
            Charset c = Charset.forName(n);
            StringBuilder s = new StringBuilder(n + " " + c.name());
            for (int i = 0; i < 256; i++) { String t = new String(new byte[] {(byte) i}, c); s.append(' ').append(t.length() == 1 ? t.charAt(0) : 0xFFFD).append(""); if (t.length() == 1) { s.setLength(s.length() - 1); s.append((int) t.charAt(0)); } }
            System.out.println(s);
        }
        Charset c = Charset.forName("SJIS");
        for (int h = 0x81; h < 0xFD; h++) {
            StringBuilder s = new StringBuilder("SJIS2 " + h);
            for (int l = 0x40; l < 0xFD; l++) { String t = new String(new byte[] {(byte) h, (byte) l}, c); s.append(' ').append(t.length() == 1 ? (int) t.charAt(0) : 0xFFFD); }
            System.out.println(s);
        }
    }
}
