#!/bin/sh
# Recording Android document provider. All documents are synthetic JVM
# values. The test never opens a file, URI, vault, or network connection.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood/Phone.java
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-backup.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
cat >Backup.java <<'JAVA'
import java.io.*;
import java.util.*;

class Backup {
    record Uri(String id) {}
    record Doc(String name, String kind, int version) {}
    static final Uri tree = new Uri("test");
    static final String name = "fixture";
    static final Map<Uri,Doc> docs = new LinkedHashMap<>();
    static String mode;
    static int last;
    static Uri add(Doc d) {
        Uri u = new Uri("doc-" + ++last);
        docs.put(u, d);
        return u;
    }
    static Uri find(String label) {
        for (var entry : docs.entrySet()) if (entry.getValue().name.equals(label)) return entry.getKey();
        return null;
    }
    static class Cursor implements AutoCloseable {
        Iterator<Map.Entry<Uri,Doc>> iterator = docs.entrySet().iterator();
        Map.Entry<Uri,Doc> row;
        boolean moveToNext() {
            if (!iterator.hasNext()) return false;
            row = iterator.next();
            return true;
        }
        String getString(int at) {
            return at == 0 ? row.getKey().id : at == 1 ? row.getValue().name : row.getValue().kind;
        }
        public void close() {}
    }
    static class android {
        static class content {
            static class ContentResolver {
                Cursor query(Uri u, String[] columns, Object a, Object b, Object c) {
                    return mode.equals("query") ? null : new Cursor();
                }
            }
        }
    }
    static class App {
        android.content.ContentResolver getContentResolver() { return new android.content.ContentResolver(); }
    }
    static App app = new App();
    static class DocumentsContract {
        static class Document {
            static final String COLUMN_DOCUMENT_ID = "id", COLUMN_DISPLAY_NAME = "name", COLUMN_MIME_TYPE = "mime", MIME_TYPE_DIR = "dir";
        }
        static Uri buildChildDocumentsUriUsingTree(Uri u, String id) { return u; }
        static String getTreeDocumentId(Uri u) { return u.id; }
        static Uri buildDocumentUriUsingTree(Uri u, String id) { return new Uri(id); }
        static Uri createDocument(Object r, Uri parent, String kind, String label) {
            assert find(label) == null;
            return mode.equals("create") ? null : add(new Doc(label, kind, 0));
        }
        static Uri renameDocument(Object r, Uri u, String label) throws IOException {
            Doc d = docs.get(u);
            if (label.startsWith(name + ".previous") && mode.equals("park")) return null;
            if (label.equals(name) && d.version == 2) {
                if (mode.equals("null") || mode.equals("rollback")) return null;
                if (mode.equals("throw")) throw new IOException();
                if (mode.equals("suffix")) label += " (1)";
            }
            if (d.version == 1 && label.equals(name) && mode.equals("rollback")) return null;
            assert find(label) == null;
            Doc renamed = new Doc(label, d.kind, d.version);
            if (mode.equals("stable")) { docs.put(u, renamed); return u; }
            docs.remove(u);
            return add(renamed);
        }
        static boolean deleteDocument(Object r, Uri u) {
            Doc d = docs.get(u);
            if (d.version == 1) assert find(name) != null && docs.get(find(name)).version == 2;
            assert d.version != 3;
            return docs.remove(u) != null;
        }
    }
    static Uri top(Uri u) { return u; }
    static String called(Uri u) { return docs.containsKey(u) ? docs.get(u).name : ""; }
    static void write(Uri u, byte[] bytes) throws IOException {
        if (mode.equals("write")) throw new IOException();
        Doc d = docs.get(u);
        assert d.version == 0;
        docs.put(u, new Doc(d.name, d.kind, bytes[0]));
    }
    static boolean same(Uri u, byte[] b) { return !mode.equals("other"); }
JAVA
sed -n '/^    private static void replace(Uri tree,/,/^    }/p' "$src" >>Backup.java
cat >>Backup.java <<'JAVA'
    public static void main(String[] args) throws Exception {
        for (String how : List.of("new", "stable", "changed", "query", "create", "write", "park", "null", "throw", "rollback", "suffix", "dir", "duplicate", "other")) {
            mode = how;
            docs.clear();
            if (!mode.equals("new")) add(new Doc(name, mode.equals("dir") ? "dir" : "file", 1));
            if (mode.equals("duplicate")) add(new Doc(name, "file", 1));
            Uri a = add(new Doc(name + ".part", "file", 3));
            Uri b = add(new Doc(name + ".previous", "file", 3));
            boolean ok = Set.of("new", "stable", "changed").contains(mode);
            try { replace(tree, name, new byte[]{2}); assert ok : mode; }
            catch (IOException e) { assert !ok : mode; }
            assert docs.get(a).version == 3 && docs.get(b).version == 3;
            if (mode.equals("rollback")) assert docs.get(find(name + ".previous.1")).version == 1;
            else assert docs.get(find(name)).version == (ok ? 2 : 1) : mode;
            if (ok) assert docs.size() == 3;
        }
        System.out.println("Android document replacement passed 14 provider scenarios");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Backup.java
java -XX:ActiveProcessorCount=1 -Xmx64m -ea Backup
