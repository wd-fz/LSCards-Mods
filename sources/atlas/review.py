"""Check only the six candidate archives in a disposable, unsigned catalog.

The repository's published catalog, validator pin and signing workflow stay
unchanged. This exercise is deliberately independent of a production release.
"""

import argparse
import json
import shutil
import subprocess
import sys
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory

from collection import MANIFEST, OUT

ROOT = Path(__file__).resolve().parents[2]
CANDIDATE = ROOT / "candidates" / "atlas"


def review(client: Path, compare: bool):
    with TemporaryDirectory() as tmp:
        here = Path(tmp)
        for name in ("review.pem", "revision"):
            shutil.copyfile(ROOT / name, here / name)
        (here / "tools").mkdir()
        for name in ("catalog.py", "listing.py", "verify.dart"):
            shutil.copyfile(ROOT / "tools" / name, here / "tools" / name)
        shutil.copytree(CANDIDATE / "mods", here / "mods", symlinks=True)
        subprocess.run(
            [sys.executable, "tools/catalog.py", "--draft", "--client", str(client)],
            cwd=here,
            check=True,
        )
        catalog = json.loads((here / "draft/catalog.json").read_text())
        if "signature" in catalog:
            raise ValueError("Expected unsigned candidates")
        mods = {m["slug"]: m for m in catalog["mods"]}
        total = collectible = 0
        sums = []
        for key, (title, version, _) in MANIFEST.items():
            slug = "deepshawn" if key == "wwii" else key
            info = mods.pop(slug)
            (release,) = info["versions"]
            if (info["title"], info["id"], release["version"]) != (
                title,
                slug,
                version,
            ):
                raise ValueError(f"Candidate identity mismatch for {key}")
            total += release["cards"]
            collectible += release["collectible"]
            relative = f"mods/{slug}/{version}.kpack"
            sums.append(f"{release['sha256']}  {relative}")
            if compare:
                digest = sha256((OUT / f"{key}.kpack").read_bytes()).hexdigest()
                if digest != release["sha256"]:
                    raise ValueError(f"Rebuild differs from {relative}")
        if mods or (total, collectible) != (17537, 17120):
            raise ValueError("Wrong candidate set or card counts")
        if sorted(sums) != sorted(
            (CANDIDATE / "SHA256SUMS.txt").read_text().splitlines()
        ):
            raise ValueError("Checksum list does not match the packages")
        print(
            f"Verified {len(sums)} candidate packs, {total} cards, {collectible} collectible"
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--client", type=Path, required=True, help="Expanded client checkout"
    )
    parser.add_argument(
        "--compare", action="store_true", help="Also compare with local rebuild"
    )
    options = parser.parse_args()
    review(options.client.resolve(), options.compare)
