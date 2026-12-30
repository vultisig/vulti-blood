#!/usr/bin/env python3
"""Synthetic words.pack boundaries from blood/ui_app/core/words.blood."""
import json, struct, sys, tempfile, unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "blood/i18n"))
from pack import pack


class PackBounds(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)

    def write(self, lang, entries):
        (self.folder / (lang + ".json")).write_text(json.dumps(entries), encoding="utf-8")

    def reject(self):
        for store in (False, True):
            with self.subTest(store=store), self.assertRaises(ValueError):
                pack(self.folder, store)

    def test_directory(self):
        for i in range(63):
            self.write(str(i), {"test": "value"})
        self.assertEqual(struct.unpack_from("<I", pack(self.folder), 4)[0], 64)
        self.write("more", {})
        self.reject()

    def test_reserved(self):
        self.write("keys", {"test": "value"})
        self.reject()

    def test_language_bytes(self):
        self.write("123456é", {"test": "value"})
        self.assertEqual(pack(self.folder)[28:36], "123456é".encode())
        self.write("1234567é", {"test": "value"})
        self.reject()

    def test_text_bytes(self):
        self.write("en", {"test": "x" * 65535})
        self.assertTrue(pack(self.folder))
        self.write("en", {"test": "x" * 65536})
        self.reject()

    def test_count(self):
        entries = {str(i): "v" for i in range(65536)}
        self.write("en", entries)
        self.assertEqual(struct.unpack_from("<I", pack(self.folder, store=True), 48)[0], 65536)
        self.write("fr", {"extra": "v"})
        self.reject()

    def check_size(self, keys):
        # Each encoded text has a u16 length. The key block starts with a u32.
        for extra in (0, 1):
            texts = [f"{i:02}" + "v" * 65532 for i in range(64)]
            texts[0] = texts[0][:-4] if keys else texts[0]
            texts[0] += "v" * extra
            self.write("en", {t: "v" for t in texts} if keys else dict(enumerate(texts)))
            if extra:
                self.reject()
            else:
                for store in (False, True):
                    data = pack(self.folder, store)
                    self.assertEqual(struct.unpack_from("<I", data, 24 if keys else 44)[0], 4194304)

    def test_keys(self):
        self.check_size(True)

    def test_values(self):
        self.check_size(False)


if __name__ == "__main__":
    unittest.main()
