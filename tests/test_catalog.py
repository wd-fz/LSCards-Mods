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
    @classmethod
    def setUpClass(cls):
        # Keep exercising the real compact/stock-asset fixtures without
        # keeping withdrawn packages in the working tree or on Pages.
        files = tempfile.TemporaryDirectory()
        cls.addClassCleanup(files.cleanup)
        cls.legacy = Path(files.name)
        for slug in c.RETIRED:
            (cls.legacy / slug).mkdir()
            for ver in (["1.0.0", "1.0.1", "1.0.2"] if slug in ("relay", "buoy")
                        else ["1.0.0", "1.0.1"]):
                rel = f"{slug}/{ver}.kpack"
                (cls.legacy / rel).write_bytes(subprocess.check_output(
                    ["git", "show", f"{c.LAST_FULL_CATALOG}:mods/{rel}"], cwd=c.ROOT))

    def test_retired_packages_are_not_published_or_reusable(self):
        current = {p.name for p in c.MODS.iterdir()}
        self.assertTrue(current.isdisjoint(c.RETIRED))
        self.assertIn("deepshawn", current)
        if int((c.ROOT / "revision").read_text()) == 4:
            self.assertEqual(current, {"deepshawn"})
        for version in ("1.0.0", "1.0.1"):
            rel = f"mods/deepshawn/{version}.kpack"
            old = subprocess.check_output(["git", "show", f"{c.LAST_FULL_CATALOG}:{rel}"], cwd=c.ROOT)
            self.assertEqual(old, (c.ROOT / rel).read_bytes())

    def test_reject_retired_identity_even_under_a_different_slug(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(c, "MODS", Path(tmp)):
            slug = Path(tmp) / "renamed"
            slug.mkdir()
            profile = json.loads((c.ROOT / "mods/deepshawn/mod.json").read_text())
            profile["id"] = c.RETIRED["china"]
            (slug / "mod.json").write_text(json.dumps(profile))
            with self.assertRaisesRegex(ValueError, "Retired"):
                c.compile_catalog(Path(), Path(tmp))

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
            c.review(b"unreviewed", signature=(c.ROOT / "tests/fixtures/revision-2.sig").read_bytes())

    def test_submissions_use_real_packs_and_stock_references(self):
        for slug in ("relay", "buoy", "china", "japan", "deepshawn"):
            folder = (self.legacy if slug in c.RETIRED else c.MODS) / slug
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

    def test_cosmetic_versions_preserve_actual_play_and_history(self):
        seen = {}
        proof = {"id": "sample", "rulesHash": "1" * 64,
                 "networkRulesHash": "2" * 64, "restoresHistory": True}
        public = proof.copy()
        c.check_composition(public, seen)
        self.assertEqual(set(public), {"id", "rulesHash"})
        c.check_composition(proof.copy(), seen)
        for change in [{"networkRulesHash": "3" * 64}, {"restoresHistory": False}]:
            with self.assertRaises(ValueError):
                c.check_composition({**proof, **change}, seen)
        # A genuine gameplay update receives its own save namespace.
        c.check_composition({**proof, "rulesHash": "4" * 64, "networkRulesHash": "5" * 64}, seen)
        self.assertEqual(len(seen), 2)

    def test_review_guards_published_files_and_release_notes(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(c, "ROOT", Path(tmp)):
            root = c.ROOT
            folder = root / "mods/demo"
            folder.mkdir(parents=True)

            def run(*args):
                return subprocess.check_output(
                    ["git", "-c", "user.name=Test", "-c", "user.email=test@example.invalid", *args],
                    cwd=root).decode().strip()

            def save():
                run("add", ".")
                run("commit", "-qm", "fixture")
                return run("rev-parse", "HEAD")

            run("init", "-q")
            (root / "review.pem").write_text("test public key")
            (root / "revision").write_text("1")
            release = {"version": "1.0.0", "notes": "original"}
            meta = {"id": "demo", "versions": [release]}
            index = folder / "mod.json"
            index.write_text(json.dumps(meta))
            archive = folder / "1.0.0.kpack"
            archive.write_bytes(b"original")
            published = save()
            meta["summary"] = "New screenshot"
            index.write_text(json.dumps(meta))
            save()
            with self.assertRaisesRegex(ValueError, "revision"):
                c.check_history(published)
            (root / "revision").write_text("2")
            save()
            c.check_history(published)
            index.write_text(json.dumps({**meta, "versions": [{"version": "1.0.0"}]}))
            save()
            with self.assertRaisesRegex(ValueError, "Preserve historic"):
                c.check_history(published)
            index.write_text(json.dumps(meta))
            archive.write_bytes(b"replacement")
            save()
            with self.assertRaisesRegex(ValueError, "delete or replace"):
                c.check_history(published)
            archive.unlink()
            save()
            with self.assertRaisesRegex(ValueError, "delete or replace"):
                c.check_history(published)

    def test_optimizer_never_changes_rules(self):
        sample = c.preflight(self.legacy / "relay/1.0.0.kpack")
        candidate = compact(sample, io.BytesIO(sample), "1.0.1")
        self.assertEqual(candidate, c.preflight(self.legacy / "relay/1.0.1.kpack"))

    def test_inherited_audio_is_opt_in_and_reproducible(self):
        for slug in ("relay", "buoy"):
            folder = (self.legacy if slug in c.RETIRED else c.MODS) / slug
            source = c.preflight(folder / "1.0.0.kpack")
            compacted = c.preflight(folder / "1.0.1.kpack")
            candidate = c.preflight(folder / "1.0.2.kpack")
            self.assertLess(len(candidate), len(compacted))
            for prior in (source, compacted):
                self.assertEqual(candidate, compact(
                    prior, io.BytesIO(source), "1.0.2", inherit_sfx=True))
            with zipfile.ZipFile(io.BytesIO(source)) as a, zipfile.ZipFile(io.BytesIO(candidate)) as b:
                refs = json.loads(b.read("assets/stock-files.json"))
                self.assertEqual(refs, {k: c.digest(a.read(k)) for k in a.namelist()
                                        if k.startswith("assets/art/")})
                for key in a.namelist():
                    if key.startswith("rules/") or key in ("assets/presets.json", "assets/appearance.json"):
                        self.assertEqual(a.read(key), b.read(key))

    def test_custom_sounds_are_kept_and_stale_references_are_rejected(self):
        def archive(files):
            result = io.BytesIO()
            with zipfile.ZipFile(result, "w") as z:
                for name, data in files.items():
                    z.writestr(name, data)
            return result.getvalue()

        data = {"locale/zh_CN.json": "{}", "manifest.json": "{}"}
        path = "assets/sfx/play.wav"
        stored = archive({path: b"stock"})
        candidate = compact(archive({**data, path: b"custom"}), io.BytesIO(stored),
                            "1.0.2", inherit_sfx=True)
        with zipfile.ZipFile(io.BytesIO(candidate)) as z:
            self.assertEqual(z.read(path), b"custom")
        bad = archive({**data, "assets/stock-files.json": c.canonical({path: "f" * 64})})
        with self.assertRaisesRegex(ValueError, "Invalid stock reference"):
            compact(bad, io.BytesIO(stored), "1.0.2", inherit_sfx=True)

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
