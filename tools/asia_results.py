"""Summarize the checked-in paired trials without rerunning the game."""
from collections import defaultdict
import csv
import json
from statistics import mean
import zipfile

from tools.asia_guide import ARCHIVE, ROOT

STATS = ROOT / "docs/balance/1.2.0"
REPORT = ROOT / "docs/ASIA_BALANCE.md"
LEVELS = ("officer", "veteran")
GROUPS = ("japan", "legacy", "cost", "fronts", "theatres")


def load():
    samples = []
    for group in GROUPS:
        for level in LEVELS:
            with (STATS / f"{group}-{level}.csv").open(encoding="utf-8", newline="") as stream:
                for r in csv.DictReader(stream):
                    samples.append(dict(r, group=group))
    return samples


def total(rows, key):
    return sum(int(row[key]) for row in rows)


def winrate(rows):
    return (total(rows, "firstWins") + total(rows, "secondWins")) / (2 * total(rows, "pairs"))


def render():
    samples = load()

    def pick(group, left=None, right=None):
        return [r for r in samples if r["group"] == group and
                (left is None or left == r["left"]) and (right is None or right == r["right"])]

    def stat(group, left):
        rows = pick(group, left)
        n = total(rows, "pairs")
        return (f"| {left} | {winrate(rows):.2%} | {total(rows, 'firstWins') / n:.2%} | "
                f"{total(rows, 'secondWins') / n:.2%} | {total(rows, 'front3') / (2*n):.2%} | "
                f"{total(rows, 'hqLoss3') / (2*n):.2f} |")

    def compare(rows, control, title):
        return (f"| {title} | {winrate(control):.2%} | {winrate(rows):.2%} | "
                f"{(winrate(rows)-winrate(control))*100:+.2f} |")

    with zipfile.ZipFile(ARCHIVE) as z:
        zh = json.loads(z.read("locale/zh_CN.json"))
        presets = json.loads(z.read("assets/presets.json"))
    main = {zh[p["name"]]: zh["name." + p["faction"]] for p in presets}
    groups = list(dict.fromkeys(main.values()))
    chosen = list(dict.fromkeys(r["left"] for r in pick("cost")))
    six = list(dict.fromkeys(r["right"] for r in pick("japan")))
    pairs = defaultdict(list)
    games = 0
    for r in samples:
        a, b = r["left"], r["right"]
        if r["group"] in ("legacy", "cost") or a not in main or b not in main or main[a] == main[b]:
            continue
        pairs[a, b].append(r)
        games += 2 * int(r["pairs"])
    league = {}
    for (a, b), rows in pairs.items():
        league[a, b] = winrate(rows)
        league[b, a] = 1 - league[a, b]
    if len(league) != 504:
        raise ValueError("Missing inter-faction trials")

    lines = ["""# 亚洲战场 1.2.0 · 对战记录

[卡牌与打法](ASIA.md) · [预组牌表](asia/decks.md) · [逐组计数](balance/1.2.0/) · [模拟程序](../tools/asia_matchups.dart)

## 日本低费体系

「疾行纵队」的 39 张牌里有 30 张只需 1K 或 2K。「分割战线」用步兵炮、二式内火艇与登陆队配合五种针对抵抗的指令。下表比较它们和旧牌表面对相同六套中国卡组时的表现。每行 12,000 局，先后手各半。

| 1.2.0 日本牌表 | 胜率 | 先手 | 后手 | 第三回合控线 | 敌方总部平均净损失 |
|---|---:|---:|---:|---:|---:|"""]
    for left in ("机动作战", "战车突进", "山道先遣", "疾行纵队", "分割战线", "暹罗湾机动"):
        lines.append(stat("japan", left))

    lines += ["""
控线和净损失在该牌表第三个己方回合结束前取样，提前结束的对局取终局。总部净损失按初始 20 点防御减去当时防御计算，限定在 0 到 20 之间。回复可能抵消此前造成的伤害。

### 针对抵抗的指令有什么作用

两组单位、牌序位置和费用曲线相同。对照组把 3 张切断联络、3 张烟幕分割、3 张交叉弹幕、2 张夜间照明和 2 张交通线遮断依次换成同数量的参谋地图、月下潜入、舰炮齐射、航迹推算和九三式鱼雷。每行每组 2,000 局。

| 中国对手 | 同费普通指令 | 分割战线 | 胜率变化（百分点） |
|---|---:|---:|---:|"""]
    for right in six:
        lines.append(compare(pick("japan", "分割战线", right), pick("japan", "同费对照", right), right))

    lines += ["""
对「抵抗联防」的对局中，同费对照赢了 716 局，分割战线赢了 915 局。换入这批指令也会损失其他对局所需的通用单解与过牌。实验只能说明整组换牌的效果，无法单独归因给其中一张牌。

### 只改自愿参军

使用同一份 1.2.0 组合牌库。对照组在模拟进程内仅将自愿参军的费用改回 2K，发布文件始终为 5K。日本用机动作战、疾行纵队和分割战线，各对手每组 6,000 局。星火相传未带自愿参军，可核对两组动作总数、控线与胜负完全一致。

| 中国对手 | 2K 时日本胜率 | 5K 时日本胜率 | 胜率变化（百分点） |
|---|---:|---:|---:|"""]
    for right in six + [None]:
        current = [r for r in pick("japan", right=right) if r["left"] in chosen]
        lines.append(compare(current, pick("cost", right=right), right or "合计"))

    lines += ["""
### 旧牌表导入测试

双方牌表和初始牌序均保持不变。这里比较两个完整版本，同时包含日本三张旧牌的数值调整和中国指令费用调整。机动作战来自额外测试牌表，其他两套来自 1.1.0 预组。每行每组 12,000 局。

| 日本牌表 | 1.1.0 | 1.2.0 | 胜率变化（百分点） |
|---|---:|---:|---:|"""]
    for left in dict.fromkeys(r["left"] for r in pick("legacy")):
        lines.append(compare(pick("japan", left), pick("legacy", left), left))

    lines += [f"""
## 六个主阵营的预组交叉测试

25 套预组，不计主阵营相同的对局，共 252 种组合、{games:,} 局。下表把每个组合的两种难度和先后手合并，再按组合等权平均。日本专项测试的场次更多，等权可以避免这些对局主导结果。表格按行读取，表示行阵营面对列阵营的预组平均胜率。""",
              "", "| 主阵营 | " + " | ".join(groups) + " |", "|---|" + "---:|" * len(groups)]
    for force in groups:
        values = []
        for other in groups:
            scores = [v for (a, b), v in league.items() if main[a] == force and main[b] == other]
            values.append(f"{mean(scores):.1%}" if scores else "—")
        lines.append(f"| {force} | " + " | ".join(values) + " |")

    lines += ["", "### 各套预组", "", "每个异阵营对手各计一份。后两列标出表现最好的对局和最吃力的对局，供选牌与测试参考。",
              "", "| 主阵营 | 预组 | 对手数 | 平均胜率 | 优势对局 | 困难对局 |", "|---|---|---:|---:|---|---|"]
    for force in groups:
        for left, nation in main.items():
            if nation != force:
                continue
            values = sorted((v, b) for (a, b), v in league.items() if a == left)
            low, high = values[0], values[-1]
            lines.append(f"| {force} | {left} | {len(values)} | {mean(v for v, _ in values):.1%} | "
                         f"{high[1]} {high[0]:.1%} | {low[1]} {low[0]:.1%} |")

    lines += [f"""
## 复测方法

共 {2*total(samples, 'pairs'):,} 局、{total(samples, 'actions'):,} 个动作，含旧版、费用和同费指令对照。模拟使用 [LSCards 1.18.5](https://github.com/wd-fz/LSCards/commit/257dcefe6bbe880513e7334e9f47076d729acd264d1ee42370238e3bc5c60f31) 的基础包、规则引擎和客户端 AI。每局两方难度相同，仅使用各自的玩家视角。遇到非法操作或 600 步未分胜负时，程序会报错停止。AI 对留牌、解场和指令时机的判断有限，以上为固定牌表的模拟结果，不能直接推断真人胜率。

[对局列表](../tests/fixtures/asia/)使用种子序号从 470000 开始，种子为 `12345 + 977 × 序号`。每个种子交换先后手各打一局。japan、legacy 和 cost 各取 500 个种子，fronts、theatres 各取 160 个。CSV 的 firstWins、secondWins、front3 和 hqLoss3 均以 left 列的牌组为准。三套中国挑战牌表和机动作战见[补充牌表](../tests/fixtures/japan/challenge.json)。

在仓库根目录运行。下面用一个独立目录存放客户端和复测文件，不会替换仓库的历史记录或发布验证器。""", "",
              r"""```bash
set -eu
work=$(mktemp -d)
client="$work/LSCards"
git clone https://github.com/wd-fz/LSCards.git "$client"
git -C "$client" checkout --detach 257dcefe6bbe880513e7334e9f47076d729acd264d1ee42370238e3bc5c60f31
(cd "$client" && flutter pub get --enforce-lockfile)
dart compile exe --packages="$client/.dart_tool/package_config.json" tools/asia_matchups.dart -o "$work/trial"
for level in officer veteran; do
  for group in japan legacy cost fronts theatres; do
    pack=mods/deepshawn/1.2.0.kpack
    mode=()
    n=500
    case "$group" in
      legacy) pack=mods/deepshawn/1.1.0.kpack ;;
      cost) mode=(cost2) ;;
      fronts|theatres) n=160 ;;
    esac
    "$work/trial" "$client/assets/harbor.kpack" "$pack" "tests/fixtures/asia/$group.json" \
      "$level" 470000 "$n" "${mode[@]}" > "$work/$group-$level.csv"
    cmp "$work/$group-$level.csv" "docs/balance/1.2.0/$group-$level.csv"
  done
done
python3 -m tools.asia_results
```
"""]
    return "\n".join(lines)


if __name__ == "__main__":
    REPORT.write_text(render(), encoding="utf-8")
