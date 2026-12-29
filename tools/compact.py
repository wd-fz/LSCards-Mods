"""Build a new kpack without byte-identical art/sfx. No image quality loss."""
import argparse
import io
import json
import zipfile
from pathlib import Path

if __package__:
    from .catalog import ROOT, canonical, digest, preflight, require, validate_packs, version
else:
    from catalog import ROOT, canonical, digest, preflight, require, validate_packs, version

REFS = "assets/stock-files.json"


def compact(original, stock, number, *, inherit_sfx=False):
    version(number)
    with zipfile.ZipFile(io.BytesIO(original)) as z:
        items = {path: z.read(path) for path in z.namelist()}
    refs = json.loads(items.pop(REFS, b"{}"))
    with zipfile.ZipFile(stock) as z:
        # Validate every existing reference before considering an omission.
        # A custom effect, including one reusing a stock name, stays embedded.
        for path, checksum in refs.items():
            require(path.startswith(("assets/art/", "assets/sfx/")) and
                    path not in items and path in z.namelist() and
                    checksum == digest(z.read(path)), "Invalid stock reference")
        for path in list(items):
            if path.startswith(("assets/art/", "assets/sfx/")) and path in z.namelist():
                if items[path] == z.read(path):
                    refs[path] = digest(items.pop(path))
    if inherit_sfx:
        refs = {path: sha for path, sha in refs.items() if not path.startswith("assets/sfx/")}
    if refs:
        items[REFS] = canonical(refs)
    words = json.loads(items["locale/zh_CN.json"])
    words["mod.meta.version"] = number
    items["locale/zh_CN.json"] = canonical(words)
    manifest = json.loads(items.pop("manifest.json"))
    manifest["cosmeticHash"] = digest(canonical(
        {p: digest(x) for p, x in items.items() if not p.startswith("rules/")}))
    items["manifest.json"] = canonical(manifest)
    output = io.BytesIO()
    with zipfile.ZipFile(output, "w") as archive:
        for name, data in sorted(items.items()):
            method = zipfile.ZIP_STORED if name.endswith((".webp", ".jpg", ".png")) else zipfile.ZIP_DEFLATED
            archive.writestr(zipfile.ZipInfo(name, date_time=(2000, 1, 1, 0, 0, 0)),
                             data, compress_type=method, compresslevel=9)
    return output.getvalue()


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source", type=Path)
    cli.add_argument("number", help="New version, e.g. 1.0.1")
    cli.add_argument("--client", type=Path, default=ROOT / ".validator")
    cli.add_argument("--inherit-stock-sfx", action="store_true",
                     help="Use the game's default sounds for byte-identical sound files")
    args = cli.parse_args()
    client = args.client.resolve()
    before = preflight(args.source)
    info = validate_packs(client, [args.source])[0]
    require(version(args.number) > version(info["version"]), "Increment the version")
    output = args.source.with_name(args.number + ".kpack")
    result = compact(before, client / "assets/harbor.kpack", args.number,
                     inherit_sfx=args.inherit_stock_sfx)
    # Never overwrite an existing release, even when called by mistake.
    with output.open("xb") as f:
        f.write(result)
    try:
        preflight(output)
        after = validate_packs(client, [output])[0]
        require(after == {**info, "version": args.number}, "Unexpected gameplay or sound changes")
    except Exception:
        output.unlink()
        raise
    print(f"{output}: {len(before)} -> {len(result)} bytes, rules and in-game sounds unchanged")
