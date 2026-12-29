"""Build only reviewed, immutable public files. Python 3.11+, OpenSSL 3, Dart."""
import argparse
import base64
import json
import re
import shutil
import stat
import struct
import subprocess
import tempfile
import zipfile
from hashlib import sha256
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODS = ROOT / "mods"
ORIGIN = "https://cards-mods.wd-fz.org"
MB = 1024 * 1024
PUBLIC_KEY = "VR510orwBTEp5h2IeUefMGeXUqjqi0LssAnFqtnkbEQ="
# A single reviewed transition, not a general switch for deleting releases.
# This immutable Git snapshot retains all retired bytes for compatibility tests.
LAST_FULL_CATALOG = "31f2043f5ae855ad0d4a446e5bdf89c6372cc3843de72b661bc7d1612ceeb7b1"
RETIRED = {"china": "deepshawn.china", "japan": "deepshawn.japan",
           "relay": "signalIsles", "buoy": "nightRoute"}
CATEGORIES = ("阵营", "合集", "玩法", "卡牌", "美术", "其他")
VERSION = r"(?:0|[1-9][0-9]{0,5})(?:\.(?:0|[1-9][0-9]{0,5})){2}"
SLUG = r"[a-z][a-z0-9-]{1,39}"
META = {"id", "title", "author", "category", "summary", "license", "screenshots", "versions"}
RELEASE = {"version", "minClient", "notes"}


def require(test, message):
    if not test:
        raise ValueError(message)


def canonical(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode()


def digest(data):
    return sha256(data).hexdigest()


def version(value):
    require(isinstance(value, str) and re.fullmatch(VERSION, value), "Expected X.Y.Z")
    return tuple(map(int, value.split(".")))


def text(value, limit):
    require(isinstance(value, str) and value.strip() == value and value
            and len(value.encode("utf-16-le")) <= 2 * limit
            and not re.search(r"[\0-\x1f\x7f\u202a-\u202e\u2066-\u2069]", value),
            "Invalid text field")
    return value


def regular(path, limit):
    mode = path.lstat()
    require(stat.S_ISREG(mode.st_mode) and 0 < mode.st_size <= limit, "Invalid file or size")
    return path.read_bytes()


def preflight(path):
    """Bound ZIP input before invoking the full game validator."""
    data = regular(path, 24 * MB)
    with zipfile.ZipFile(path) as archive:
        rows = archive.infolist()
        require(1 <= len(rows) <= 257 and sum(r.file_size for r in rows) <= 49 * MB,
                "Too many ZIP entries or too much data")
        names = set()
        for row in rows:
            name = row.filename
            require(row.orig_filename == name and name not in names and len(name) <= 180
                    and re.fullmatch(r"(?:manifest\.json|(?:rules|locale)/[\w.-]+\.json|assets/(?:[\w.-]+/)*[\w.-]+)", name, re.ASCII)
                    and ".." not in name and "/./" not in name
                    and not stat.S_ISLNK(row.external_attr >> 16) and row.file_size <= 8 * MB
                    and row.compress_type in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED)
                    and not row.flag_bits & 1, "Invalid ZIP entry")
            names.add(name)
        require({"manifest.json", "rules/cards.json", "rules/factions.json"} <= names,
                "Missing mandatory entry")
        require(archive.testzip() is None, "CRC mismatch")
    return data


def screenshot(path):
    data = regular(path, 1024 * 1024)
    require(len(data) >= 30 and data[:4] == b"RIFF" and data[8:12] == b"WEBP"
            and int.from_bytes(data[4:8], "little") == len(data) - 8,
            "Screenshots must be still WebP files")
    kind = data[12:16]
    if kind == b"VP8 ":
        width, height = struct.unpack("<HH", data[26:30])
        width, height = width & 16383, height & 16383
    elif kind == b"VP8L":
        dim = int.from_bytes(data[21:25], "little")
        width, height = (dim & 16383) + 1, ((dim >> 14) & 16383) + 1
    else:
        require(kind == b"VP8X" and not data[20] & 2, "Unsupported WebP type")
        width, height = [1 + int.from_bytes(data[p:p+3], "little") for p in (24, 27)]
    require(1 <= width <= 2560 and 1 <= height <= 2560, "Screenshot exceeds 2560px")
    return data


def place(out, relative, data):
    dest = out / relative
    dest.parent.mkdir(exist_ok=True, parents=True)
    dest.write_bytes(data)
    return {"url": f"{ORIGIN}/{relative}", "size": len(data), "sha256": digest(data)}


def validate_packs(client, inputs):
    config = client / ".dart_tool/package_config.json"
    require(config.exists(), "Run flutter pub get in the validator checkout")
    raw = subprocess.check_output(["dart", f"--packages={config}", ROOT / "tools/verify.dart",
                                   client / "assets/harbor.kpack", *inputs], timeout=900)
    results = json.loads(raw)
    require(len(results) == len(inputs), "Incomplete client validation")
    return results


def check_composition(info, seen):
    # One save namespace must remain playable across cosmetic re-issues.
    # Do not send a validator-computed network hash to the room service.
    network = info.pop("networkRulesHash")
    history = info.pop("restoresHistory")
    require(isinstance(network, str) and re.fullmatch("[0-9a-f]{64}", network)
            and isinstance(history, bool), "Missing composition proof")
    key = (info["id"], info["rulesHash"])
    observed = (network, history)
    require(seen.setdefault(key, observed) == observed,
            "Cosmetic update changed the combined rules or historic training")


def compile_catalog(client, out):
    revision = int(regular(ROOT / "revision", 16))
    require(0 < revision < 2**31, "Invalid revision")
    require(1 <= len(list(MODS.iterdir())) <= 500, "Invalid mod count")
    mods, ids, inputs, expected = [], set(), [], []
    for folder in sorted(MODS.iterdir()):
        slug = folder.name
        require(re.fullmatch(SLUG, slug) and not folder.is_symlink() and folder.is_dir(),
                "Invalid mod directory")
        mod = json.loads(regular(folder / "mod.json", 128 * 1024))
        require(set(mod) == META and mod["category"] in CATEGORIES, "Unexpected metadata")
        for key, limit in [("title", 48), ("summary", 600), ("author", 48), ("id", 80), ("license", 100)]:
            text(mod[key], limit)
        require(slug not in RETIRED and mod["id"] not in RETIRED.values(),
                "Retired names and pack IDs cannot be reused")
        require(mod["id"] not in ids, "Duplicate pack ID")
        ids.add(mod["id"])
        mod["slug"] = slug
        shots = folder / "screenshots"
        require(not shots.is_symlink() and shots.is_dir() and isinstance(mod["screenshots"], list)
                and 1 <= len(mod["screenshots"]) <= 6
                and set(mod["screenshots"]) == {x.name for x in shots.iterdir()},
                "Expected 1–6 named screenshots")
        images = []
        for name in mod["screenshots"]:
            require(re.fullmatch(r"[a-zA-Z0-9_-]{1,64}\.webp", name), "Invalid screenshot path")
            data = screenshot(shots / name)
            images.append(place(out, f"images/{digest(data)}.webp", data))
        mod["screenshots"] = images
        versions = mod["versions"]
        require(isinstance(versions, list) and 1 <= len(versions) <= 200,
                "Expected 1–200 releases")
        known = {"mod.json", "screenshots"}
        previous = None
        for release in versions:
            require(set(release) == RELEASE, "Unexpected release metadata")
            text(release["notes"], 600)
            number = release["version"]
            v = version(number)
            require(previous is None or v < previous, "Releases must be newest first")
            previous = v
            version(release["minClient"])
            filename = f"{number}.kpack"
            known.add(filename)
            archive = folder / filename
            data = preflight(archive)
            with zipfile.ZipFile(archive) as entries:
                if "assets/stock-files.json" in entries.namelist():
                    require(version(release["minClient"]) >= (1, 18, 0),
                            "Stock asset references require 1.18.0 or later")
            release.update(place(out, f"packs/{slug}/{number}/{slug}.kpack", data))
            inputs.append(archive)
            expected.append((mod, release))
        require(known == {x.name for x in folder.iterdir()}, "Unregistered file")
        mods.append(mod)
    results = validate_packs(client, inputs)
    compositions = {}
    for (mod, release), info in zip(expected, results):
        check_composition(info, compositions)
        # Keep the optimizer's sound comparison local. An author can still
        # deliberately publish new sounds in a normal cosmetic release.
        require(re.fullmatch("[0-9a-f]{64}", info.pop("mixedSfxHash")),
                "Missing sound verification")
        for key in ("id", "title", "version", "author"):
            require(info.pop(key) == (release if key == "version" else mod)[key],
                    f"{mod['slug']}: .kpack identity mismatch ({key})")
        require(info["engine"] in (1, 2) and
                (info["engine"] != 2 or version(release["minClient"]) >= (1, 16, 0)),
                "Incompatible script engine")
        release.update(info)
    return {"format": 1, "revision": revision, "mods": mods}


def check_history(base):
    # Check both PRs and direct pushes. Historic archives are append-only.
    require(re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", base), "Invalid Git base")
    if not base.strip("0"):
        return
    def prior(path):
        return subprocess.check_output(["git", "show", f"{base}:{path}"], cwd=ROOT)
    changed = subprocess.check_output(
        ["git", "diff", "--name-only", "--no-renames", "-z", base, "HEAD", "--",
         "mods", "review.pem", "catalog.sig", "revision"], cwd=ROOT).decode().split("\0")
    if not any(changed):
        return
    require(regular(ROOT / "review.pem", 256) == prior("review.pem"), "Review key is pinned")
    require(int(regular(ROOT / "revision", 16)) > int(prior("revision")),
            "Increment revision for a new publication")
    old = subprocess.check_output(
        ["git", "ls-tree", "-r", "--name-only", "-z", base, "mods"], cwd=ROOT)
    previous_paths = set(old.decode().split("\0")) - {""}
    if base == LAST_FULL_CATALOG and int(regular(ROOT / "revision", 16)) == 4:
        # Release 4 may remove exactly the four complete folders, with no
        # additions or edits to any other package. Normal checks still apply
        # to the two combined releases and to every subsequent revision.
        retiring = {p for p in previous_paths if p.split("/")[1] in RETIRED}
        require({p for p in changed if p.startswith("mods/")} == retiring
                and all(not (ROOT / "mods" / slug).exists() for slug in RETIRED),
                "Revision 4 must only retire the four reviewed listings")
        previous_paths -= retiring
    for path in previous_paths:
        if path.endswith(".kpack"):
            require(path not in changed, "Do not delete or replace a published version")
        if path.endswith("/mod.json"):
            then = json.loads(prior(path))
            now = json.loads(regular(ROOT / path, 128 * 1024))
            require(then["id"] == now["id"]
                    and now["versions"][-len(then["versions"]):] == then["versions"],
                    "Preserve historic IDs, notes and minimum versions")


def check_public_key():
    public = ROOT / "review.pem"
    der = subprocess.check_output(["openssl", "pkey", "-pubin", "-in", public, "-outform", "DER"])
    require(der == bytes.fromhex("302a300506032b6570032100") + base64.b64decode(PUBLIC_KEY),
            "Unexpected review key")
    return public


def review(payload, key=None, signature=None):
    public = check_public_key()
    require(key is None or signature is None, "Specify only one signing mode")
    with tempfile.TemporaryDirectory() as temp:
        data = Path(temp) / "payload"
        data.write_bytes(payload)
        if key is not None:
            key = key.expanduser().resolve(strict=True)
            require(not key.is_relative_to(ROOT) and not key.stat().st_mode & 0o077,
                    "Keep the private key outside this checkout with mode 0600")
            signature = subprocess.check_output(
                ["openssl", "pkeyutl", "-sign", "-rawin", "-inkey", key, "-in", data])
        else:
            if signature is None:
                signature = regular(ROOT / "catalog.sig", 128)
            signature = base64.b64decode(signature.strip(), validate=True)
        raw = Path(temp) / "signature"
        raw.write_bytes(signature)
        require(len(signature) == 64, "Bad signature length")
        subprocess.run(["openssl", "pkeyutl", "-verify", "-rawin", "-pubin", "-inkey",
                        public, "-in", data, "-sigfile", raw], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return base64.b64encode(signature).decode()


HEADERS = """/*
  Access-Control-Allow-Origin: *
  Access-Control-Allow-Methods: GET, HEAD, OPTIONS
  Access-Control-Expose-Headers: Content-Length, ETag, Cache-Control
  X-Content-Type-Options: nosniff
  Referrer-Policy: no-referrer
  Content-Security-Policy: default-src 'none'; img-src 'self'; style-src 'self'; base-uri 'none'; frame-ancestors 'none'
/catalog.json
  Content-Type: application/json; charset=utf-8
  Cache-Control: no-cache, max-age=0, must-revalidate
/packs/*
  Content-Type: application/octet-stream
  Cache-Control: public, max-age=31536000, immutable
/images/*
  Cache-Control: public, max-age=31536000, immutable
"""


def build(args):
    check_public_key()
    if args.base:
        check_history(args.base)
    out = ROOT / ("draft" if args.draft else "dist")
    require(not out.is_symlink(), "Bad output directory")
    with tempfile.TemporaryDirectory(dir=ROOT) as temp:
        staging = Path(temp)
        catalog = compile_catalog(args.client.resolve(), staging)
        payload = canonical(catalog)
        if not args.draft:
            signature = regular(args.signature, 128) if args.signature else None
            if args.verify_catalog:
                published = json.loads(regular(args.verify_catalog, MB))
                signature = published.pop("signature").encode("ascii")
                require(canonical(published) == payload, "Published catalog differs from checkout")
            catalog["signature"] = review(payload, args.sign, signature)
        data = canonical(catalog) + b"\n"
        # Ensure a draft can still fit its Ed25519 signature before signing.
        require(len(data) + (103 if args.draft else 0) <= MB, "Catalog exceeds 1 MiB")
        if args.verify_catalog:
            require(data == regular(args.verify_catalog, MB), "Expected canonical signed catalog")
        (staging / "catalog.json").write_bytes(data)
        if not args.draft:
            config = args.client.resolve() / ".dart_tool/package_config.json"
            subprocess.run(["dart", f"--packages={config}", ROOT / "tools/verify.dart",
                            "--catalog", staging], check=True, timeout=900)
            if args.sign:
                # Publish the signature only after the shipping client accepts
                # the exact directory and every payload.
                detached = staging / "catalog.sig"
                detached.write_text(catalog["signature"] + "\n", encoding="ascii")
                detached.replace(ROOT / "catalog.sig")
        (staging / "_headers").write_text(HEADERS)
        (staging / "404.html").write_text("<!doctype html><title>404</title>404")
        from listing import render
        render(staging, catalog)
        if out.exists():
            shutil.rmtree(out)
        staging.rename(out)
    print(f"{out.name}: revision {catalog['revision']}, {len(catalog['mods'])} mods, "
          f"payload sha256 {digest(payload)}")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--client", type=Path, default=ROOT / ".validator")
    p.add_argument("--base", help="Base Git commit for append-only checks")
    mode = p.add_mutually_exclusive_group()
    mode.add_argument("--draft", action="store_true", help="Validate unsigned PR, never deploy")
    mode.add_argument("--sign", type=Path, metavar="PEM", help="Reviewer only, offline")
    mode.add_argument("--signature", type=Path, help="Verify a detached public signature")
    mode.add_argument("--verify-catalog", type=Path, help="Rebuild and compare a signed catalog.json")
    build(p.parse_args())
