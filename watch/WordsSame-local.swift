// ON A MAC: what the app's OWN lookup (apple/Shared/Core/Words.swift, compiled with this file) gives for each key the
// watch needs, in every language, from one folder of lists. watch/words-same-local.sh runs it on the whole lists and on
// the shipped ones and compares the two outputs: a key that is missing shows as English in the second and the lines differ.
//
//   words-same <folder with words/ and core.json> <manifest of watch/words-watch-local.py>
//
// One line a language and key: tr with two values, say, and trn for seven counts (a plural's forms; for a text, the key).
import Foundation

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let manifest = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))) as! [String: Any]
let keys = (manifest["keys"] as! [String: Any]).keys.sorted()
var lines = 0, translated = 0
for language in ["en"] + Words.languages {
    Words.use(language, from: folder)
    precondition(Words.language == language)
    for key in keys {
        let text = tr(key, "A", "B")
        var out = [language, key, text, say(key)]
        for n in [0, 1, 2, 5, 12, 22, 100] { out.append(trn(n, key, "B")) }
        if text != Words.put(Words.plain(key), ["A", "B"]) { translated += 1 }
        print(String(data: try! JSONSerialization.data(withJSONObject: out, options: [.withoutEscapingSlashes]), encoding: .utf8)!)
        lines += 1
    }
}
FileHandle.standardError.write("words-same: \(keys.count) keys, \(lines) lines, \(translated) of them not the English text\n".data(using: .utf8)!)
