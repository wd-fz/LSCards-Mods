import io
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

from tools import catalog as c
from tools.compact import compact


class Checks(unittest.TestCase):
    def test_canonical_json_and_versions(self):
        self.assertEqual(c.canonical({"b": 2, "a": "夜"}), '{"a":"夜","b":2}'.encode())
        self.assertGreater(c.version("1.10.0"), c.version("1.9.20"))
        for bad in ("01.0.2", "1.0", "../1", "-1.0.0", "1.0.0-beta", "1.2.3\n"):
            with self.assertRaises(ValueError):
                c.version(bad)
        for bad in ("", " name", "name\n", "a\u202eb"):
            with self.assertRaises(ValueError):
                c.text(bad, 10)

    def test_bad_zip(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "bad.kpack"
            for name in ("../out", "/etc/file", r"assets\bad", "assets/../a", "_worker.js"):
                with zipfile.ZipFile(p, "w") as z:
                    for f in ("manifest.json", "rules/cards.json", "rules/factions.json", name):
                        z.writestr(f, b"{}")
                with self.assertRaises(ValueError):
                    c.preflight(p)
            p.write_bytes(b"short")
            with self.assertRaises(zipfile.BadZipFile):
                c.preflight(p)
            p.unlink()
            p.symlink_to(c.ROOT / "review.pem")
            with self.assertRaises(ValueError):
                c.regular(p, 256)

    def test_signature_binds_contents(self):
        with self.assertRaises(subprocess.CalledProcessError):
            c.review(b"unreviewed")

    def test_submissions_use_real_packs_and_stock_references(self):
        for slug in ("relay", "buoy", "china", "japan", "deepshawn"):
            folder = c.MODS / slug
            old = c.preflight(folder / "1.0.0.kpack")
            new = c.preflight(folder / "1.0.1.kpack")
            self.assertLess(len(new), len(old))
            with zipfile.ZipFile(io.BytesIO(old)) as a, zipfile.ZipFile(io.BytesIO(new)) as b:
                for key in a.namelist():
                    if key.startswith("rules/"):
                        self.assertEqual(a.read(key), b.read(key))
                if slug in ("relay", "buoy"):
                    refs = json.loads(b.read("assets/stock-files.json"))
                    self.assertEqual(len(refs), 34)
                    for key, sha in refs.items():
                        self.assertNotIn(key, b.namelist())
                        self.assertEqual(sha, c.digest(a.read(key)))

    def test_optimizer_never_changes_rules(self):
        sample = c.preflight(c.MODS / "relay/1.0.0.kpack")
        candidate = compact(sample, io.BytesIO(sample), "1.0.1")
        self.assertEqual(candidate, c.preflight(c.MODS / "relay/1.0.1.kpack"))

    def test_bad_metadata_never_reaches_validator(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(c, "MODS", Path(tmp)):
            directory = Path(tmp) / "bad"
            directory.mkdir()
            (directory / "mod.json").write_text("{}")
            with self.assertRaises(ValueError):
                c.compile_catalog(Path(), Path(tmp))

    def test_output_paths_are_derived(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)
            result = c.place(out, "packs/test/1.0.0/test.kpack", b"x")
            self.assertEqual(result["url"], c.ORIGIN + "/packs/test/1.0.0/test.kpack")
            self.assertEqual(result["size"], 1)
            self.assertIn("Access-Control-Allow-Origin: *", c.HEADERS)
            self.assertIn("immutable", c.HEADERS)


if __name__ == "__main__":
    unittest.main()
