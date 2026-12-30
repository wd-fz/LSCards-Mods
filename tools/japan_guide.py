"""Build the 1.1.0 field guide from the same definitions as the client."""
import json
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "sources/deepshawn/1.1.0"
DOCUMENT = ROOT / "docs/JAPAN.md"
KINDS = dict(infantry="步兵", tank="坦克", artillery="火炮", fighter="战斗机",
             bomber="轰炸机", order="指令", counter="反制", token="衍生牌")
RARITIES = dict(standard="普通", limited="限定", special="特殊", elite="精英")
STRATEGY = {
    "海空协同": "起手留海军设营队，先找飞机，再让当回合的第一架轰炸机获得防御。"
              "留住三式飞燕，星形发动机换装就能多抽两张牌。面对守护线，先用月下潜入。",
    "山道先遣": "科科达搬运队可以补充山地牌。先部署廉价山地单位，再让南海支队和辎重班进场。"
              "前线安全时让山岳支队进入前线补牌，等对方铺开再交反斜面射击。",
    "战车突进": "九五式轻战车先探手牌，二式内火艇进入前线加强攻击。"
              "九七式中战车在场时用新炮塔换装改造另一辆轻车，保留原车还能继续享受费用返还。",
    "纵深防御": "用海岸步兵稳住总部。面对空军留八八式高射炮和夜航截击。"
              "敌军大量集结时再用第五炮兵司令部清场，局势稳定时改选两个速射炮班。",
}


def read(name):
    return json.loads((SOURCE / (name + ".json")).read_text(encoding="utf-8"))


def render():
    cards, decks, refs = read("cards"), read("presets"), read("references")
    names = {c["rule"]["id"]: c["name"] for c in cards}
    result = ["""# 中国与日本 1.1.0 · 日本卡牌图鉴

[模组下载](https://cards-mods.wd-fz.org/#deepshawn) · [对战数据与额外卡组](JAPAN_BALANCE.md) · [卡牌源文件](../sources/deepshawn/1.1.0)

在「模组工坊 → 官方仓库」更新并启用 1.1.0，打开「卡组构筑 → 复制预组」。东京是总部，另选 39 张牌。日本作为盟国时可借用至多 12 张牌，不能带精英。

中日各有 **130 张可组牌**。日本保留原有 47 张牌的名称、标识、类型和稀有度，调整了每张牌的规则，另有 83 张新牌。9 张衍生牌和东京不计入这 130 张。中国的卡牌、南京和三套预组保持原样。旧版卡组可用分享码导入新版，原对局和三关追加训练请切回 1.0.x 继续。

## 选择预组

![客户端中的海空协同卡牌](../mods/deepshawn/screenshots/air.webp)
"""]
    for deck in decks:
        name = deck["title"]
        entries = "、".join(f"{names[k]} ×{v}" for k, v in deck["copies"].items())
        result += [f"### {name}", "", STRATEGY[name], "", "<details><summary>查看 39 张牌</summary>",
                   "", entries, "", "</details>", ""]
    result += ["""## 历史取材

瓜岛的补给和撤收行动在游戏中形成了三种不同的时间选择。「东京快车」可立即恢复指挥点或补充人手和弹药，「浮桶补给」把额外资源留到下回合，「瓜岛撤收」让一支部队退出战斗，之后可以再次部署。

「新炮塔换装」取材于九七式中战车的火炮和炮塔改装。「星形发动机换装」取材于三式飞燕机体改装星形发动机的五式战斗机。转换保留场上位置，不触发新单位的部署效果。三式中战车等主要用于本土防御准备的装备，按设计用途推演。

![瓜岛补给、海上运输和舰队作战](../mods/deepshawn/screenshots/sea.webp)

下表的资料链接用于查考装备、编制和作战背景。战时手册、战史、博物馆馆藏与后来的百科资料有不同的记录口径。通用单位和战术以同类史实为灵感，属性、数值、行动顺序及跨战区组合均属游戏设计。新增插图由 AI 生成，用来表现题材，不能作为装备识别或历史影像使用。

原合包作者为 DeepShawn。日本篇重制由 chorusfruit-233 维护，沿用 AGPL-3.0-only。图鉴和参考资料不打入下载包。

## 查牌

单位栏按攻击／防御和行动费排列。费用为打出卡牌所需的指挥点。衍生牌只能通过效果获得。
"""]
    result += [" · ".join(f"[{title}](#{title})" for title in KINDS.values()), ""]
    for key, title in KINDS.items():
        group = [c for c in cards if ("token" if c["rule"].get("token") else c["rule"]["kind"]) == key]
        result += [f"### {title}", "", f"共 {len(group)} 张。", ""]
        if key == "tank":
            result += ["![战车、步兵和火炮](../mods/deepshawn/screenshots/land.webp)", ""]
        if key == "artillery":
            result += ["![山地与阵地防御](../mods/deepshawn/screenshots/ridge.webp)", ""]
        result += ["| 牌名 | 费用 | 稀有度 | 攻／防 · 行动费 | 效果 | 取材与设计 |",
                   "|---|---:|---|---|---|---|"]
        for c in sorted(group, key=lambda x: (x["rule"]["cost"], x["name"])):
            r = c["rule"]
            stats = f"{r['attack']}/{r['health']} · {r['operation']}" if "attack" in r else "—"
            rarity = KINDS[r["kind"]] if key == "token" else RARITIES[r["rarity"]]
            url = quote(c["ref"], safe=":/#%?=&-_.")
            citation = f'[{refs[c["ref"]]}]({url})'
            result.append(f"| {c['name']} | {r['cost']} | {rarity} | {stats} | "
                          f"{c['text'] or '—'} | {c['history']} {citation} |")
        result.append("")
    return "\n".join(result)


if __name__ == "__main__":
    DOCUMENT.write_text(render(), encoding="utf-8")
