"""Write the 1.2.0 card reference and deck lists from the published sources."""
import json
import zipfile
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "sources/deepshawn/1.2.0"
OUTPUT = ROOT / "docs/asia"
ARCHIVE = ROOT / "mods/deepshawn/1.2.0.kpack"
TYPES = dict(infantry="步兵", tank="坦克", artillery="火炮", fighter="战斗机",
             bomber="轰炸机", order="指令", counter="反制", headquarters="总部")
RARITIES = dict(standard="普通", limited="限定", special="特殊", elite="精英")
SECTIONS = {
    "japan": ("日本", "japan"),
    "china": ("中国", "china"),
    "pacific": ("美国太平洋军", "pacific"),
    "seac": ("英印军", "seac"),
    "aif": ("澳大利亚", "aif"),
    "fareast": ("苏联远东军", "fareast"),
    "allies": ("纯盟国", "siam", "burma", "indochina", "phil", "knil",
               "nzforce", "korea", "mongol", "levant", "corridor"),
}


def read(name):
    return json.loads((SOURCE / (name + ".json")).read_text(encoding="utf-8"))


def prints():
    for page in sorted((SOURCE / "cards").glob("*.json")):
        yield from read("cards/" + page.stem)


def render():
    refs = read("references")
    labels = {k["id"]: k["name"] for k in read("keywords")}
    profiles = {f["id"]: f for f in read("factions")}
    rows = list(prints())
    with zipfile.ZipFile(ARCHIVE) as pack:
        zh = json.loads(pack.read("locale/zh_CN.json"))
        cards = {c["id"]: c for c in json.loads(pack.read("rules/cards.json"))}

    def name(key):
        return zh["name." + key]

    def entry(row):
        rule = row["rule"]
        ref = refs[row["ref"]]
        link = quote(ref["url"], safe=":/?=&%#_-.~")
        info = f"{row['history']}[{ref['title']}]({link})"
        title = row["name"]
        kind = TYPES[rule["kind"]]
        if rule["kind"] == "headquarters":
            return f"| {title} | {kind} | {rule['health']} 防御 | — | {info} |"
        rarity = RARITIES[rule["rarity"]]
        stats = f"{rule['cost']}K"
        if "attack" in rule:
            stats += f" · {rule['attack']}/{rule['health']} · {rule['operation']}K"
        tags = [labels[k] for k in sorted(rule.get("keywords", {}))]
        body = " ".join([*(f"**{tag}**" for tag in tags), row["text"]]).strip()
        return f"| {title} | {kind} · {rarity} | {stats} | {body or '—'} | {info} |"

    for slug, (heading, *factions) in SECTIONS.items():
        lines = [f"# 亚洲战场 · {heading}", "",
                 "[入门与词条](../ASIA.md) · [全部新预组](decks.md) · [对战记录](../ASIA_BALANCE.md)", "",
                 "下表收录 1.2.0 新增牌。单位数值依次为部署费用、攻击/防御和行动费。"
                 "指令和反制只列打出费用。史料链接提供历史背景，卡牌效果为玩法设计。", ""]
        if slug in ("japan", "china"):
            lines += ["## 本版调整", ""]
            if slug == "china":
                lines += ["**自愿参军**由 2K 调整到 **5K**。特殊指令，抽 3 张牌，己方总部 +6 防御。"
                          "总部已有 20 防御时可加到 26。", ""]
            else:
                lines += ["**自行车步兵**的防御从 1 提高到 2。**三八式步枪班**和**九二式步兵炮**"
                          "的行动费从 1K 降到 0K。可与[日本篇旧牌](../JAPAN.md)配合。", ""]
        for faction in factions:
            cards_here = [r for r in rows if r["rule"]["faction"] == faction]
            n = sum(r["rule"]["kind"] != "headquarters" for r in cards_here)
            lines += [f"## {name(faction)} · 新增 {n} 张可组牌", ""]
            if faction in profiles:
                lines += [profiles[faction]["theme"], ""]
            lines += ["| 名称 | 类型与稀有度 | 数值 | 卡面 | 背景与资料 |",
                      "|---|---|---|---|---|"]
            for row in sorted(cards_here, key=lambda r: r["rule"].get("cost", -1)):
                lines.append(entry(row))
            sheets = sorted({r["art"].split("/")[0] for r in cards_here})
            sources = []
            for sheet in sheets:
                path = "../../sources/deepshawn/1.2.0"
                sources.append(f"[{sheet} 规则]({path}/cards/{sheet}.json) · "
                               f"[插图]({path}/art/ap-{sheet}.webp)")
            lines += ["", " · ".join(sources), ""]
        yield slug + ".md", "\n".join(lines)

    lines = ["# 亚洲战场 · 18 套新预组", "",
             "[返回入门](../ASIA.md) · [对战记录](../ASIA_BALANCE.md) · "
             "[牌表源文件](../../sources/deepshawn/1.2.0/presets.json)", "",
             "在卡组构筑中按下列名称复制预组。每套由 39 张可组牌和主阵营总部组成。"
             "同费牌按名称排列，预组的实际顺序以游戏导出为准。", ""]
    presets = read("presets")
    for faction in ("japan", "china", "pacific", "seac", "aif", "fareast"):
        lines += ["## " + name(faction), ""]
        for preset in (p for p in presets if p["faction"] == faction):
            copies = preset["copies"]
            ally = preset.get("ally")
            allied = sum(n for cid, n in copies.items() if cards[cid]["faction"] != faction)
            partner = f"盟国为{name(ally)}，共 {allied} 张" if ally else "纯主国"
            cheap = sum(n for cid, n in copies.items() if cards[cid]["cost"] <= 2)
            lines += [f"### {preset['title']}", "",
                      f"{partner}。费用不高于 2K 的牌有 {cheap} 张。", "",
                      preset["guide"], "",
                      "| 费用 | 张数 | 牌表 |", "|---:|---:|---|"]
            for cost in sorted({cards[key]["cost"] for key in copies}):
                keys = sorted((k for k in copies if cards[k]["cost"] == cost), key=name)
                contents = "、".join(name(key) + (f" ×{copies[key]}" if copies[key] > 1 else "")
                                    for key in keys)
                lines.append(f"| {cost}K | {sum(copies[k] for k in keys)} | {contents} |")
            lines.append("")
    yield "decks.md", "\n".join(lines)


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for filename, contents in render():
        (OUTPUT / filename).write_text(contents, encoding="utf-8")
