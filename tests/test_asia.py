"""Check the independent Asia release, catalogue sources and paired trials."""
from collections import Counter
import csv
from hashlib import sha256
import json
from itertools import combinations
import struct
import unittest
from urllib.parse import urlsplit
import zipfile

from tools import asia_guide as guide
from tools import asia_results as report

ROOT = guide.ROOT
VERSION = "1.2.0"
PREVIOUS = guide.ARCHIVE.with_name("1.1.0.kpack")
DATA = ROOT / "docs/balance" / VERSION


def by_id(values):
    return {v["id"]: v for v in values}


class Asia(unittest.TestCase):
    def test_unchanged_prints_and_five_credit_order(self):
        notes = (guide.SOURCE / "README.md").read_text(encoding="utf-8")
        self.assertIn(sha256(guide.ARCHIVE.read_bytes()).hexdigest(), notes)
        self.assertIn(f"{guide.ARCHIVE.stat().st_size:,}", notes)
        changes = {
            "china.volunteer": ("cost", 2, 5),
            "japan.gun92": ("operation", 1, 0),
            "japan.rifle38": ("operation", 1, 0),
            "japan.bicycle": ("health", 1, 2),
        }
        with zipfile.ZipFile(PREVIOUS) as previous, zipfile.ZipFile(guide.ARCHIVE) as current:
            old = by_id(json.loads(previous.read("rules/cards.json")))
            now = by_id(json.loads(current.read("rules/cards.json")))
            self.assertEqual(len(now), 561)
            self.assertEqual(len(old), 289)
            for key, (field, former, value) in changes.items():
                self.assertEqual(old[key][field], former)
                old[key][field] = value
            self.assertEqual(old, {key: now[key] for key in old})
            self.assertEqual(now["china.volunteer"]["kind"], "order")
            self.assertEqual(now["china.volunteer"]["rarity"], "special")
            decks = json.loads(current.read("assets/presets.json"))
            self.assertEqual(decks[:7], json.loads(previous.read("assets/presets.json")))
            self.assertEqual(len(decks), 25)
            for key in previous.namelist():
                if key.startswith("assets/art/"):
                    self.assertEqual(previous.read(key), current.read(key), key)
            self.assertFalse({"assets/japan.json", "assets/manuscript.json",
                              "assets/training.json"} & set(current.namelist()))
            locale = json.loads(current.read("locale/zh_CN.json"))
            self.assertEqual(locale["mod.meta.version"], VERSION)
            self.assertEqual(locale["name.china.volunteer"], "自愿参军")
            self.assertEqual(locale["text.china.volunteer"],
                             json.loads(previous.read("locale/zh_CN.json"))["text.china.volunteer"])

    def test_new_rules_decks_and_art(self):
        source = list(guide.prints())
        self.assertEqual(len(source), 272)
        self.assertEqual(len({r["name"] for r in source}), 272)
        self.assertEqual(Counter(r["rule"]["kind"] for r in source), dict(
            infantry=81, tank=25, artillery=20, fighter=25, bomber=16,
            order=75, counter=26, headquarters=4))
        self.assertEqual(Counter(r["rule"].get("rarity") for r in source),
                         {"standard": 92, "limited": 92, "special": 64, "elite": 20, None: 4})
        self.assertEqual(Counter(r["rule"]["cost"] for r in source
                                 if r["rule"]["faction"] == "japan"),
                         {1: 5, 2: 8, 3: 2, 4: 1})
        expected = {f"{f.stem[3:]}/{i}" for f in (guide.SOURCE / "art").glob("ap-*.webp")
                    for i in range(16)}
        self.assertCountEqual(expected, [r["art"] for r in source])
        with zipfile.ZipFile(guide.ARCHIVE) as archive:
            for sub, glob in [("art", "ap-*.webp"), ("insignia", "*.png")]:
                for path in (guide.SOURCE / sub).glob(glob):
                    data = archive.read(f"assets/{sub}/{path.name}")
                    self.assertEqual(data, path.read_bytes())
                    if sub == "insignia":
                        self.assertTrue(data.startswith(b"\x89PNG\r\n\x1a\n"))
                        self.assertEqual(struct.unpack(">II", data[16:24]), (192, 192))
            styles = json.loads(archive.read("assets/appearance.json"))
            for row in source:
                sheet, index = row["art"].split("/")
                style = styles[row["rule"]["id"]]
                self.assertEqual((style["art"], style["index"], style["rows"], style["columns"]),
                                 (f"ap-{sheet}.webp", int(index), 4, 4))
            labels = json.loads(archive.read("rules/keywords.json"))
            self.assertEqual({k["name"] for k in labels}, {"跟进", "滩头", "空投", "接替", "纵进"})
            self.assertEqual({k["id"] for k in labels},
                             {k for r in source for k in r["rule"].get("keywords", {})})
            cards = by_id(json.loads(archive.read("rules/cards.json")))
            allies = {f["id"] for f in guide.read("factions") if f.get("allyOnly")}
            decks = guide.read("presets")
            self.assertEqual(len(allies), 10)
            self.assertEqual(Counter(p["ally"] for p in decks if "ally" in p), Counter(allies))
            self.assertEqual(Counter(p["faction"] for p in decks),
                             dict.fromkeys(("japan", "china", "seac", "pacific", "aif", "fareast"), 3))
            for deck in decks:
                copies = deck["copies"]
                self.assertEqual(sum(copies.values()), 39)
                foreign = [k for k in copies if cards[k]["faction"] != deck["faction"]]
                self.assertLessEqual(sum(copies[k] for k in foreign), 12)
                for k in foreign:
                    self.assertEqual(cards[k]["faction"], deck["ally"])
                    self.assertNotEqual(cards[k]["rarity"], "elite")
            rush = next(p["copies"] for p in decks if p["title"] == "疾行纵队")
            self.assertEqual(sum(n for k, n in rush.items() if cards[k]["cost"] <= 2), 30)
            tech = next(p["copies"] for p in decks if p["title"] == "分割战线")
            self.assertTrue({"japan." + s for s in ("cutWire", "crossSmoke", "nightScreen",
                                                   "crossfire", "railStrike")} <= set(tech))

    def test_guide_and_references(self):
        for filename, source in guide.render():
            self.assertEqual(source, (guide.OUTPUT / filename).read_text(encoding="utf-8"))
        refs = guide.read("references")
        self.assertEqual(set(refs), {p["ref"] for p in guide.prints()})
        for value in refs.values():
            url = urlsplit(value["url"])
            self.assertTrue(value["title"].strip() and url.hostname and url.scheme == "https")
            self.assertFalse(url.username or url.password)
        for page in guide.prints():
            self.assertTrue(page["history"].strip())

    def test_paired_results_and_controls(self):
        self.assertEqual(report.REPORT.read_text(encoding="utf-8"), report.render())
        samples = {}
        games = 0
        for group, pairs, count in [("japan", 500, 42), ("legacy", 500, 18),
                                    ("cost", 500, 18), ("fronts", 160, 120),
                                    ("theatres", 160, 126)]:
            fixture = ROOT / "tests/fixtures/asia" / (group + ".json")
            rows = json.loads(fixture.read_bytes())
            expected = {(a, b) for a in rows for b in rows[a]}
            self.assertEqual(len(expected), count)
            for level in ("officer", "veteran"):
                with (DATA / f"{group}-{level}.csv").open(encoding="utf-8", newline="") as stream:
                    results = list(csv.DictReader(stream))
                self.assertCountEqual(((r["left"], r["right"]) for r in results), expected)
                for row in results:
                    self.assertEqual((row["level"], int(row["start"]), int(row["pairs"])),
                                     (level, 470000, pairs))
                    values = tuple(int(row[key]) for key in
                                   ("firstWins", "secondWins", "front3", "hqLoss3", "turns", "actions"))
                    first, second, front, loss, turns, actions = values
                    self.assertTrue(0 <= first <= pairs and 0 <= second <= pairs)
                    self.assertTrue(0 <= front <= 2 * pairs and 0 <= loss <= 40 * pairs)
                    self.assertTrue(2 * pairs <= turns <= actions <= 1200 * pairs)
                    samples[group, level, row["left"], row["right"]] = values
                    games += 2 * pairs
        self.assertEqual(games, 313440)
        with zipfile.ZipFile(guide.ARCHIVE) as pack:
            names = json.loads(pack.read("locale/zh_CN.json"))
            main = {names[p["name"]]: p["faction"] for p in json.loads(pack.read("assets/presets.json"))}
        coverage = {frozenset((x, y)) for x, y in combinations(main, 2) if main[x] != main[y]}
        self.assertEqual(len(coverage), 252)
        for level in ("officer", "veteran"):
            actual = [frozenset((a, b)) for group, pilot, a, b in samples
                      if group in ("japan", "fronts", "theatres") and level == pilot
                      and a in main and b in main and main[a] != main[b]]
            self.assertCountEqual(actual, coverage)
        # 星火相传 has no 自愿参军. The two runs must therefore be identical,
        # down to the total actions and the third-turn pressure measurements.
        for level in ("officer", "veteran"):
            for deck in ("机动作战", "疾行纵队", "分割战线"):
                self.assertEqual(samples["cost", level, deck, "星火相传"],
                                 samples["japan", level, deck, "星火相传"])
