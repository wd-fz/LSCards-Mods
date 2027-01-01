"""Build the local package, offline card index and attribution sheets."""

import csv
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile

from collection import DATA, MANIFEST, OUT

ROOT = Path(__file__).parent
client = Path(sys.argv[1]).resolve()
dest = OUT / "export"
dest.mkdir(exist_ok=True)
prefix = "LSCards-Oils"
packs = {}
for key, (title, version, path) in MANIFEST.items():
    name = ("ThreeBody" if title == "三体" else title) + "-" + version + ".kpack"
    file = dest / name
    shutil.copyfile(OUT / (key + ".kpack"), file)
    packs[key] = file
    with ZipFile(file) as z:
        assert z.testzip() is None
        meta = json.loads(z.read("locale/zh_CN.json"))
        assert (
            meta["mod.meta.version"] == version
            and meta["mod.meta.author"] == "DeepShawn"
        )


def save_csv(name, headers, rows):
    with (dest / name).open("w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(headers)
        for row in rows:
            w.writerow(
                [
                    "'" + v
                    if isinstance(v, str)
                    and v.startswith(("=", "+", "-", "@", "\t", "\r"))
                    else v
                    for v in row
                ]
            )


raw = (OUT / "lookup.json").read_text()
rows = json.loads(raw)
assert sum(r[12] in ("新增", "原有") for r in rows) == 17120
assert sum(r[12] == "新增" for r in rows) == 15592
assert len({x[1] for x in rows}) == len(rows) == 17537
plates = (OUT / "thumbs.json").read_text()
sheets = json.loads(plates)
assert all(
    r[14] in sheets and 0 <= r[15] < sheets[r[14]][0] * sheets[r[14]][1] for r in rows
)
html = (ROOT / "album.html").read_text()
html = html.replace("__CARDS__", raw.replace("<", "\\u003c")).replace(
    "__PLATES__", plates
)
(dest / (prefix + ".html")).write_text(html)
save_csv(
    "cards.csv",
    [
        "模组",
        "内部编号",
        "名称",
        "阵营",
        "类型",
        "稀有度",
        "费用",
        "行动费",
        "攻击",
        "防御",
        "效果",
        "旧名或检索标签",
        "收录",
        "词条说明",
    ],
    (c[:14] for c in rows),
)


def artwork_sources():
    cards = {c[1]: c for c in rows}
    seen = set()
    for key in MANIFEST:
        oil = json.loads((OUT / f"{key}.oil.json").read_text())
        with ZipFile(packs[key]) as z:
            for i, sheet in enumerate(oil["sheets"]):
                image = z.read(f"assets/art/{key}-oil-{i:03}.webp")
                assert hashlib.sha256(image).hexdigest() == sheet["sha"]
        for cell in oil["cells"]:
            card_id = cell["id"]
            assert card_id not in seen
            seen.add(card_id)
            plate, cell_id = cell["motif"].split(":")
            source = f"{plate}.png"
            assert (ROOT / "oils" / source).is_file()
            y, x = divmod(int(cell_id), 6)
            assert 0 <= y < 6
            yield [
                *cards[card_id][:3],
                source,
                y + 1,
                x + 1,
                cell["mood"],
                cell["zoom"],
                "是" if cell["flip"] else "否",
            ]
    assert seen == cards.keys()


save_csv(
    "illustrations.csv",
    ["模组", "内部编号", "名称", "原稿", "行", "列", "氛围", "取景倍率", "镜像"],
    artwork_sources(),
)


def sources():
    with (DATA / "anomalies.tsv").open() as f:
        for code, title, creator, group, level, tags in csv.reader(f, delimiter="\t"):
            yield [
                code,
                title,
                creator,
                level,
                tags,
                "https://scp-wiki.wikidot.com/" + code.lower(),
                "https://scp-wiki-cn.wikidot.com/" + code.lower(),
            ]


save_csv(
    "projects.csv",
    [
        "编号",
        "检索标题",
        "创建账号",
        "等级",
        "选用标签",
        "英文原条目与署名",
        "中文条目与译者",
    ],
    sources(),
)


def reference():
    with ZipFile(MANIFEST["scp"][2]) as z:
        old = json.loads(z.read("locale/zh_CN.json"))
    legacy = json.loads((DATA / "legacy_names.json").read_text())
    for c in rows:
        if c[0] != "SCP" or (
            c[1] not in legacy and not c[1].startswith(("response.", "case."))
        ):
            continue
        name = c[2]
        prior = old.get("name." + c[1], "")
        note = "新增项目" if not prior else "沿用或规范原名"
        if name.startswith("MTF "):
            note = "新增特遣队" if not prior else "补全或规范队名"
            if not name[4].isascii():
                url = "https://scp-wiki-cn.wikidot.com/task-forces-cn"
            elif "Phi-9 " in name or "Chi-85 " in name:
                url = "https://scp-wiki.wikidot.com/task-forces-complete-list"
            else:
                url = "https://scp-wiki-cn.wikidot.com/task-forces"
        else:
            url = "https://scp-wiki.wikidot.com/" + "-".join(
                name.lower().split("-")[:2]
            )
        if prior and not c[1].startswith("scp.c0"):
            note = "原扩展单位按题材配号，游戏改编"
        if c[1] in ("scp.c030", "scp.c031", "scp.c040"):
            note = "手稿有编号，队名暂定"
            url = ""
        if c[1] == "scp.c060":
            note = "保留手稿编号，移除括注"
            url = ""
        if c[1] == "scp.c047":
            note = "按亚伯校正编号"
        if c[1] == "scp.c023":
            note = "按落锤校正编号"
        if c[1] == "scp.c033":
            note = "按 Rho-9 校正队名"
        yield [c[1], name, prior, c[12], note, url]


aliases = list(reference())
assert len(aliases) == 1673
save_csv(
    "SCP-names.csv",
    ["卡牌ID", "当前名称", "旧卡名", "收录", "处理说明", "参考"],
    aliases,
)
save_csv(
    "SCP-legacy.csv",
    ["卡牌ID", "当前名称", "旧卡名", "收录", "处理说明", "参考"],
    [row for row in aliases if row[2]],
)


# Keep all packaging independent of the official release pipeline and signing keys.
def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


checklist = dest / "SHA256SUMS.txt"
checklist.write_text("".join(f"{digest(f)}  {f.name}\n" for f in packs.values()))
# Include the tested client patch even when the reviewer used git apply
# --index in a clean checkout without creating a local commit.
subprocess.run(["git", "-C", client, "diff", "--quiet"], check=True)
tree = subprocess.check_output(["git", "-C", client, "write-tree"], text=True).strip()
source = dest / "client-source.zip"
subprocess.run(
    [
        "git",
        "-C",
        client,
        "archive",
        "--format=zip",
        "--prefix=LSCards/",
        "-o",
        source.resolve(),
        tree,
    ],
    check=True,
)
with ZipFile(dest / (prefix + "-local.zip"), "w", ZIP_DEFLATED, compresslevel=6) as z:
    for file in packs.values():
        z.write(file, "mods/" + file.name, compress_type=ZIP_STORED)
    z.write(checklist, "mods/" + checklist.name)
    for file in (
        "cards.csv",
        "illustrations.csv",
        "projects.csv",
        "SCP-names.csv",
        "SCP-legacy.csv",
    ):
        z.write(dest / file, "tables/" + file)
    z.write(ROOT / "serve.py", "serve.py")
    z.write(ROOT / "START.txt", "开始使用.txt")
    z.write(ROOT / "README.md", "README.md")
    z.write(ROOT / "SOURCES.md", "资料来源.md")
    z.write(client / "LICENSE", "LICENSE")
    z.write(source, "source/client-source.zip", compress_type=ZIP_STORED)
    for filename in (
        "check_play.dart",
        "check_projects.dart",
        "check_effects.dart",
        "check_keywords.dart",
        "build_packs.dart",
    ):
        z.write(ROOT.parent / filename, "source/sources/" + filename)
    for file in sorted(ROOT.rglob("*")):
        if file.is_file() and not set(file.parts).intersection(
            ["__pycache__", "node_modules"]
        ):
            z.write(
                file,
                "source/sources/atlas/" + str(file.relative_to(ROOT)),
                compress_type=ZIP_STORED if file.suffix == ".png" else ZIP_DEFLATED,
            )
    web = client / "build/web"
    assert (web / "main.dart.wasm").is_file() and (web / "main.dart.js").is_file()
    for file in sorted(web.rglob("*")):
        if not file.is_file() or file.suffix in [".map", ".symbols"]:
            continue
        key = "client/" + str(file.relative_to(web))
        if file.name == "index.html":
            z.writestr(
                key, file.read_text().replace('<base href="/">', '<base href="./">')
            )
        else:
            z.write(file, key)
    z.write(dest / (prefix + ".html"), "图鉴.html")
    capture = client / "build/review/atlas.png"
    if capture.is_file():
        z.write(capture, "搜索实测.png")
    poster = client / "build/review/oil-cards.png"
    if poster.is_file():
        z.write(poster, "油画版卡面.png")
with ZipFile(dest / (prefix + "-local.zip")) as z:
    assert z.testzip() is None
    for file in packs.values():
        assert hashlib.sha256(z.read("mods/" + file.name)).hexdigest() == digest(file)
print("verified", len(packs), "packs and", len(rows), "indexed rows in", dest)

# Smaller standalone downloads for users who only need one component.
with ZipFile(dest / (prefix + "-local.zip")) as all_files:
    for name, include in (
        (
            "mods",
            (
                "mods/",
                "tables/",
                "油画版卡面.png",
                "资料来源.md",
                "README.md",
                "开始使用.txt",
                "LICENSE",
            ),
        ),
        (
            "client",
            (
                "client/",
                "serve.py",
                "source/client-source.zip",
                "开始使用.txt",
                "LICENSE",
            ),
        ),
    ):
        filename = dest / f"{prefix}-{name}.zip"
        with ZipFile(filename, "w", ZIP_DEFLATED) as part:
            for info in all_files.infolist():
                if info.filename.startswith(include):
                    part.writestr(
                        info.filename,
                        all_files.read(info),
                        compress_type=info.compress_type,
                    )
        with ZipFile(filename) as part:
            assert part.testzip() is None
        print(name, filename.stat().st_size)
