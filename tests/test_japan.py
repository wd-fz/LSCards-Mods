"""Audit the 1.1.0 source, public guide and balanced-seat evidence offline."""
import csv
import json
import unittest
import zipfile
from collections import Counter
from itertools import product
from urllib.parse import urlsplit

from tools import japan_guide as guide


class Japan(unittest.TestCase):
    def test_card_pool_and_guide(self):
        cards = guide.read("cards")
        playable = [row["rule"] for row in cards if not row["rule"].get("token")]
        self.assertEqual(len(cards), 139)
        self.assertEqual(Counter(c["kind"] for c in playable),
                         dict(infantry=26, tank=13, artillery=11, fighter=12,
                              bomber=11, order=41, counter=16))
        self.assertEqual(Counter(c["rarity"] for c in playable),
                         dict(standard=31, limited=42, special=36, elite=21))
        self.assertEqual(guide.DOCUMENT.read_text(encoding="utf-8"), guide.render())
        refs = guide.read("references")
        self.assertEqual(set(refs), {row["ref"] for row in cards})
        for url, title in refs.items():
            parts = urlsplit(url)
            self.assertTrue(parts.scheme == "https" and parts.hostname and not parts.username)
            self.assertTrue(title.strip())
        self.assertEqual(set(guide.STRATEGY), {p["title"] for p in guide.read("presets")})

    def test_source_art_and_public_payload(self):
        files = list((guide.SOURCE / "art").glob("jp-*.webp"))
        expected = {f"{f.stem[3:]}/{i}" for f in files for i in range(16)}
        actual = [c["art"] for c in guide.read("cards") if "art" in c]
        self.assertEqual(len(expected), 96)
        self.assertCountEqual(actual, expected)
        with zipfile.ZipFile(guide.ROOT / "mods/deepshawn/1.1.0.kpack") as pack:
            for f in files:
                self.assertEqual(pack.read("assets/art/" + f.name), f.read_bytes())
            # Never import a legacy replay patch into a new ruleset.
            self.assertTrue(set(pack.namelist()).isdisjoint({
                "assets/japan.json", "assets/manuscript.json", "assets/training.json"}))

    def test_recorded_samples_cover_both_seats_and_all_matchups(self):
        jp = {p["title"] for p in guide.read("presets")}
        cn = {"星火相传", "烽火山河", "鹰击长空"}
        for group, start, pairs, extra in [
            ("prior", 10000, 200, None), ("main", 10000, 200, "legacy"),
            ("holdout", 50000, 400, None), ("challenge", 80000, 140, "challenge"),
            ("duel", 120000, 400, "duel"),
        ]:
            players = dict(japan=jp.copy(), china=cn.copy())
            if group == "prior":
                players["japan"] = {"海空协同", "山道先遣"}
            if extra:
                file = guide.ROOT / "tests/fixtures/japan" / (extra + ".json")
                for deck in json.loads(file.read_text(encoding="utf-8")):
                    players[deck["faction"]].add(deck["name"])
            for level in ("officer", "veteran"):
                table = guide.ROOT / "docs/balance/1.1.0" / f"{group}-{level}.csv"
                with table.open(encoding="utf-8", newline="") as stream:
                    rows = list(csv.DictReader(stream))
                self.assertCountEqual([(r["japan"], r["china"]) for r in rows],
                                      product(players["japan"], players["china"]))
                for r in rows:
                    self.assertEqual((r["level"], int(r["start"]), int(r["pairs"])),
                                     (level, start, pairs))
                    for k in ("jpFirstWins", "jpSecondWins"):
                        self.assertTrue(0 <= int(r[k]) <= pairs)
                    self.assertTrue(2 * pairs <= int(r["totalTurns"]) <= int(r["totalActions"]))


if __name__ == "__main__":
    unittest.main()
