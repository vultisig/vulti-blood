"""Staged Linux translation fixtures. Use Python 3; no live catalogs."""
import json, struct, sys, unittest
from pathlib import Path
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "blood/i18n"))
from pack import check, pack


class Staging(unittest.TestCase):
    def setUp(self):
        t = TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.folder = Path(t.name)
        self.words = self.folder / "words"
        self.words.mkdir()
        self.en = self.words / "en.json"
        self.en.write_text(json.dumps({"day": {"one": "é", "other": "test" * 500}}))
        self.path = self.folder / "words.pack"

    def test_valid(self):
        check(self.folder)
        for store in (False, True):
            self.path.write_bytes(pack(self.words, store))
            check(self.folder)
        self.en.unlink()
        check(self.folder)
        self.path.unlink()
        check(self.folder)

    def test_empty_dictionary(self):
        self.en.write_text("{}")
        self.path.write_bytes(pack(self.words))
        check(self.folder)

    def test_bad_utf8_boundary(self):
        data = bytearray(pack(self.words, store=True))
        values, = struct.unpack_from("<I", data, 36)
        # Split é over two texts, keeping the sum of the lengths correct.
        struct.pack_into("<HH", data, values, 1, 2001)
        self.path.write_bytes(data)
        with self.assertRaises(ValueError):
            check(self.folder)

    def test_json_overrides(self):
        self.path.write_bytes(pack(self.words))
        for payload in (b'{', b'[]', b'\xff'):
            self.en.write_bytes(payload)
            with self.assertRaises(ValueError):
                check(self.folder)

    def test_bad_pack(self):
        good = pack(self.words)
        for data in [b'', b'VWP1', b'VWP2'+good[4:], good[:-1], good[:-1]+bytes([good[-1]^1])]:
            self.path.write_bytes(data)
            with self.assertRaises(ValueError):
                check(self.folder)

    def test_short_file_with_complete_stream(self):
        data = bytearray(pack(self.words))
        size, = struct.unpack_from("<I", data, 40)
        struct.pack_into("<I", data, 40, size + 1)
        self.path.write_bytes(data)
        with self.assertRaises(ValueError):
            check(self.folder)

    def test_directory(self):
        # Two directory entries (keys, en) at 8,28. Uncompressed keys at 48.
        for off, value in [(4, 65), (8, 0), (16, 0xffffffff), (20, 0xffffffff),
                           (44, 4194305), (48, 65537), (52, 65535)]:
            data = bytearray(pack(self.words, store=True))
            struct.pack_into('<I', data, off, value)
            self.path.write_bytes(data)
            with self.subTest(off=off), self.assertRaises(ValueError):
                check(self.folder)

    def test_short_expansion_limit(self):
        data = bytearray(pack(self.words))
        actual = struct.unpack_from('<I', data, 44)[0]
        struct.pack_into('<I', data, 44, actual - 1)
        self.path.write_bytes(data)
        with self.assertRaises(ValueError):
            check(self.folder)


if __name__ == "__main__":
    unittest.main()
