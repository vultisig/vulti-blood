#!/bin/sh
# Exercise Android's opening snapshot and the packaged Blood tables with synthetic locales.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
ws=$(cd "${1:?workspace from android/ui_shell/workspace.sh}" && pwd)
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/locales.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
j=$here/java/com/vulti/blood
view=$ws/pkg/ui/android/java/org/bloodlang/ui/BloodView.java
grep -Fq 'pub fn droid_snapshot(_h: u64, mut _out: [u8]) -> u64 { 0 }' "$here/entry.blood"
grep -Fq 'let words_ = phone_words(line[1])' "$here/entry.blood"
grep -Fq 'let s = App.new(words_)' "$here/entry.blood"
grep -Fq 'phone_words(a[1])' "$here/sheet_host.blood"
cat > Main.java <<'JAVA'
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
class Main {
    static class Context {
        String tags;
        Context getResources() { return this; }
        Context getConfiguration() { return this; }
        Context getLocales() { return this; }
        String toLanguageTags() { return tags; }
    }
    /** Place.java, where it is not the released app's place. */
    static class Place { static java.io.File files(Main m) { return m.getNoBackupFilesDir(); } }
    Context config = new Context();
    Context getResources() { return config; }
    java.io.File getNoBackupFilesDir() { return new java.io.File("/sample"); }
    byte[] initial;
JAVA
sed -n '/^    private static String tongues(/p' "$j/Phone.java" >>Main.java
sed -n '/^    public void setInitialSnapshot(/p' "$view" >>Main.java
cat >> Main.java <<'JAVA'
    byte[] start(String tags, byte[] restored) {
        config.tags = tags;
        assert tongues(config).equals(tags);
        Main view = this;
        boolean dark = false;
JAVA
sed -n '/^        view.setInitialSnapshot(/,/getBytes(StandardCharsets.UTF_8));/p' "$j/Main.java" >>Main.java
sed -n 's/^ *token = open(getContext(), \(.*\),$/        return \1;/p' "$view" >>Main.java
cat >> Main.java <<'JAVA'
    }
    public static void main(String[] args) throws Exception {
        for (int i = 0; i < args.length; i++) {
            byte[] start = new Main().start(args[i], i == 0 ? null : new byte[0]);
            Files.write(Path.of(i + ".frame"), start);
        }
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Main.java
mkdir app tables
echo 'Package { name: "app", src: ".", caps: [] }' >app/package.blood
cp "$ws/app/shares/sjson.blood" "$ws/app/core/os.blood" "$here/this_os.blood" app/
sed -n '1,/^fn Words.stands(/p; /^fn Words.stands(/,/^}/ { /^fn Words.stands(/!p; }' "$ws/app/core/words.blood" >app/words.blood
{
    echo 'namespace app'
    sed -n '/^fn phone_words(/,/^}/p' "$here/entry.blood" | sed 's/ needs { app.phone.Java }//'
} >app/host.blood
python3 - "$here/../../blood/i18n/pack.py" <<'PY'
import json, re, subprocess, sys
from pathlib import Path
source = Path("app/words.blood").read_text()
langs = json.loads(re.search(r"pub const LANGUAGES: .* = (\[.*\])", source)[1])
for tag in langs:
    Path(f"tables/{tag}.json").write_text(json.dumps({"Sample": f"Label {tag}"}))
subprocess.run([sys.executable, sys.argv[1], "tables", "words.pack"], check=True)
cases = [(tag, tag) for tag in langs] + [
    ("zh-Hant-TW,ko-KR", "ko"), ("pt-PT,de", "pt-BR"),
    ("de-DE,en-US", "de"), ("zh-HK", "en"), ("en-US", "en")]
subprocess.run(["java", "-ea", "Main", *(tags for tags, _ in cases)], check=True)
with Path("app/assets.blood").open("w") as f:
    print("namespace app.phone\npub fn asset(name: str) -> Option<Vec<u8>> {", file=f)
    for name, path in [("words/en.json", "tables/en.json"), ("words.pack", "words.pack")]:
        print(f'    if name == "{name}" {{ return .Some({list(Path(path).read_bytes())}) }}', file=f)
    print("    .None\n}", file=f)
with Path("app/locale_tests.blood").open("w") as f:
    print('namespace app\ntest "Android starts and restarts with the selected language" {', file=f)
    for i, (tags, tag) in enumerate(cases):
        frame = Path(f"{i}.frame").read_text().split("\n")
        assert frame == ["/sample", tags, "light"]
        print(f'    assert phone_words("{frame[1]}").t("Sample") == "Label {tag}"', file=f)
    print("}", file=f)
print(f"{len(langs)} language tables, {len(cases)} cold or restored snapshots")
PY
cd app
BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood test
