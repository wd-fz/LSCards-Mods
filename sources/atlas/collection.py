"""Local six-pack edition: compile editorial tables into engine card definitions.

Run from the repository root. Inputs and deterministic IDs are source controlled.
The output and caches are disposable. No downloads are needed to rebuild.
"""

import csv
import json
import re
from collections import Counter
from pathlib import Path
from random import Random

DATA = Path(__file__).parent / "data"
OUT = Path("draft/collection")
OUT.mkdir(exist_ok=True, parents=True)

MANIFEST = {
    "scp": ("SCP", "1.2.1", "mods/scp/1.1.0.kpack"),
    "mc": ("MC", "1.2.1", "mods/mc/1.1.0.kpack"),
    "wwii": ("WWII", "1.3.1", "mods/deepshawn/1.2.0.kpack"),
    "wwi": ("WWI", "1.0.1", ""),
    "wwiii": ("WWIII", "1.0.1", ""),
    "three": ("三体", "1.0.1", ""),
}
TRAITS = {
    "guard": "守护",
    "ambush": "伏击",
    "armor": "重甲",
    "blitz": "闪击",
    "smoke": "烟幕",
    "covert": "隐蔽",
    "shock": "冲击",
    "doubleStrike": "奋战",
    "mountain": "山地",
}
KINDS = ["infantry", "tank", "artillery", "fighter", "bomber"]
TRIGGERS = {
    "deploy": "部署",
    "death": "亡计",
    "turnStart": "回合开始",
    "turnEnd": "回合结束",
    "afterAttack": "攻击后",
    "kill": "击毁单位时",
    "enterFront": "进入前线时",
    "allyOrder": "己方打出指令后",
    "enemyOrder": "敌方使用指令后",
    "allyMarch": "其他友军进入前线时",
    "allyDeploy": "其他友军部署时",
    "allyDeath": "其他友军阵亡时",
    "enemyMarch": "敌方单位进入前线时",
    "hurt": "受伤后",
}
# Each row couples an engine program to what appears in the keyword glossary.
KEYS = {
    "relief": (
        "回合结束，相邻受伤友军各修复 1 点。",
        "turnEnd",
        "for u in neighbors(self) { if u.wounded { heal(u,1); } }",
    ),
    "raid": (
        "攻击后，若自身仍在前线，获得 1 指挥点。",
        "afterAttack when self.front",
        "credits(me,1);",
    ),
    "barrage": (
        "每打出两张指令，随机对一个敌军造成 2 伤害。",
        "allyOrder",
        'add(self,"节拍",1); if get(self,"节拍")>=2 { set(self,"节拍",0); damage(pick(enemies),2); }',
    ),
    "reserve": (
        "亡计，若手牌不超过 4 张，抽 1 张。",
        "death when me.handSize<=4",
        "draw(me,1);",
    ),
    "supply": ("进入前线时，获得 2 指挥点。", "enterFront", "credits(me,2);"),
    "guard": (
        "另一名友军部署在相邻位置时，该友军 +1 防御。",
        "allyDeploy when adjacent(self,source)",
        "heal(source,1);",
    ),
    "link": ("其他友军进入前线时，令其 +1 攻击。", "allyMarch", "buff(source,1,0);"),
    "armor": (
        "回合结束时，若留有 2 指挥点，自身 +1 防御。",
        "turnEnd when me.credits>=2",
        "heal(self,1);",
    ),
    "frost": (
        "主动攻击被压制的目标后，自身 +1/+1。",
        "afterAttack when target.pinned",
        "buff(self,1,1);",
    ),
    "rally": ("其他友军阵亡时，自身 +1 攻击。", "allyDeath", "buff(self,1,0);"),
    "recon": ("部署，获得情报 2。", "deploy", "intel(me,2);"),
    "pulse": ("敌方使用指令后，自身 +1/+1。", "enemyOrder", "buff(self,1,1);"),
    "echo": ("己方使用指令后，自身 +1 防御。", "allyOrder", "heal(self,1);"),
    "cycle": ("主动攻击后若存活，返回己方手牌。", "afterAttack", "recall(self);"),
    "shield": ("另一名友军阵亡时，总部 +1 防御。", "allyDeath", "heal(hq,1);"),
    "vector": (
        "部署，随机压制一个攻击不高于自身的敌军。",
        "deploy",
        "for u in shuffle(enemies) { if u.attack<=self.attack { pin(u); break; } }",
    ),
    "growth": (
        "每击毁一个单位，自身 +1/+1 并抽 1 张牌。",
        "kill",
        "buff(self,1,1); draw(me,1);",
    ),
    "scout": ("另一名友军进入前线时，获得情报 1。", "allyMarch", "intel(me,1);"),
    "fold": (
        "部署时若手中有牌，随机弃 1 张再抽 2 张。",
        "deploy when me.handSize>0",
        "discard(me); draw(me,2);",
    ),
    "refit": (
        "进入前线时，相邻友军各 +1/+1。",
        "enterFront",
        "for u in neighbors(self) { buff(u,1,1); }",
    ),
}


def records(name):
    for line in (DATA / name).read_text().splitlines():
        if line.strip() and not line.startswith("#"):
            yield line.split()


def program(event, code):
    return "on " + event + " { " + code + " }"


def rarity(cost):
    return ["standard", "limited", "special", "elite"][sum(cost > k for k in [2, 4, 7])]


def new_pack(key):
    title, version, path = MANIFEST[key]
    return {
        "key": key,
        "id": "deepshawn" if key == "wwii" else key,
        "title": title,
        "version": version,
        "base": path,
        "cards": [],
        "keywords": [],
        "factions": [],
        "decks": [],
        "renames": {},
        "names": set(),
        "ids": set(),
        "rulesSeen": set(),
    }


def keyword(p, key, name, pattern):
    desc, tr, body = KEYS[pattern]
    p["keywords"].append(
        {"id": key, "name": name, "description": desc, "source": program(tr, body)}
    )
    return key


def sig(rule):
    # Exclude identity, printing and rarity. A different picture or ID alone
    # must never count as another design.
    return json.dumps(
        {
            k: v
            for k, v in rule.items()
            if k not in ("id", "faction", "rarity", "exile")
        },
        sort_keys=True,
    )


def append(p, rule, name, text, group, art, alias=""):
    assert name and name not in p["names"], (name, rule["id"])
    assert rule["id"] not in p["ids"], rule["id"]
    p["names"].add(name)
    p["ids"].add(rule["id"])
    p["rulesSeen"].add(sig(rule))
    row = {
        "name": name,
        "text": text,
        "rule": rule,
        "group": group,
        "art": art,
        "alias": alias,
    }
    p["cards"].append(row)
    return row


def effect(code, n=1):
    return {
        "hit": (f"随机对一个敌军造成 {n} 伤害", f"damage(pick(enemies),{n});"),
        "pin": ("随机压制一个敌军", "pin(pick(enemies));"),
        "lock": ("随机抑制一个敌军", "suppress(pick(enemies));"),
        "back": ("随机将一个敌军撤回手牌", "recall(pick(enemies));"),
        "all": (f"对所有敌军造成 {n} 伤害", f"blast(enemies,{n});"),
        "fire": (f"对敌方总部造成 {n} 伤害", f"damage(enemyHQ,{n});"),
        "wall": (f"总部 +{n} 防御", f"heal(hq,{n});"),
        "intel": (f"获得情报 {n}", f"intel(me,{n});"),
        "pay": (f"获得 {n} 指挥点", f"credits(me,{n});"),
        "draw": (f"抽 {n} 张牌", f"draw(me,{n});"),
        "slot": (f"增加 {n} 个空点槽", f"slots(me,{n});"),
        "attack": (f"自身 +{n} 攻击", f"buff(self,{n},0);"),
        "guard": (f"自身 +{n} 防御", f"heal(self,{n});"),
        "help": (f"随机另一友军 +{n}/+1", f"buff(pick(others),{n},1);"),
        "near": (f"相邻友军 +1/+{n}", f"for u in neighbors(self) {{ buff(u,1,{n}); }}"),
        "squad": (f"所有友军 +{n}/+1", f"for u in allies {{ buff(u,{n},1); }}"),
        "slow": (f"随机一个敌军攻击 -{n}", f"buff(pick(enemies),-{n},0);"),
        "front": (
            f"对前线敌军造成 {n} 伤害",
            f"for u in enemies {{ if u.front {{ damage(u,{n}); }} }}",
        ),
    }[code]


def unit(
    p,
    cid,
    fac,
    group,
    name,
    kind,
    cost,
    kw,
    art,
    role,
    alias="",
    extra=(),
    special=None,
    token=False,
    fast=False,
):
    # The theme sets the first effect family. Different roles change timing,
    # stats, mobility, reaction and the secondary resource available.
    rng = Random(cid)
    pools = {
        "rapid": "hit fire pay attack near",
        "hold": "wall guard near help slow",
        "air": "pin hit lock intel fire",
        "aid": "draw help intel pay wall",
        "heavy": "hit front all slow pin",
        "stealth": "intel lock pin back slow",
        "grow": "attack guard draw help near",
        "grid": "near help wall intel squad",
    }
    kinds = {
        "rapid": "blitz shock ambush",
        "hold": "guard armor ambush",
        "air": "blitz ambush shock",
        "aid": "smoke guard blitz",
        "heavy": "armor shock blitz",
        "stealth": "covert ambush smoke",
        "grow": "shock ambush guard",
        "grid": "armor guard blitz",
    }
    when = {
        "rapid": "enterFront afterAttack kill deploy",
        "hold": "hurt turnEnd deploy death",
        "air": "afterAttack deploy kill enemyMarch",
        "aid": "deploy death allyMarch turnStart",
        "heavy": "deploy kill death",
        "stealth": "enemyOrder deploy enemyMarch turnStart",
        "grow": "hurt allyDeath allyOrder kill",
        "grid": "allyMarch allyDeploy enterFront deploy",
    }
    for attempt in range(100):
        primary = rng.choice(pools[role].split())
        if cost <= 2 and primary in ("all", "squad", "back", "front"):
            primary = rng.choice(["slow", "help", "hit", "pin", "intel"])
        tr = rng.choice(when[role].split())
        if kind not in ("infantry", "tank") and tr == "enterFront":
            tr = "afterAttack"
        if tr == "death" and primary in ("attack", "guard", "near"):
            tr = "hurt"
        if primary in ("draw", "back", "squad", "all") and tr not in (
            "deploy",
            "death",
            "kill",
        ):
            tr = rng.choice(["deploy", "death", "kill"])
        n = max(
            1, (cost + 1) // 3 + int(tr in ("death", "deploy", "kill") and cost >= 4)
        )
        if primary in ("near", "help", "squad", "draw", "all", "pay", "fire"):
            n = max(1, n - 1)
        if primary in ("draw", "squad", "near", "help", "pay"):
            n = min(n, 2)
        if primary in ("guard", "attack", "fire") and tr not in (
            "deploy",
            "death",
            "kill",
        ):
            n = 1
        label, body = effect(primary, n)
        if special:
            tr, label, body = special
        acts = [program(tr, body)]
        lines = [TRIGGERS[tr] + "，" + label + "。"]
        if not special and (cost >= 6 or attempt > 5):
            second = rng.choice(
                [
                    e
                    for e in [
                        "intel",
                        "pay",
                        "wall",
                        "hit",
                        "help",
                        "slow",
                        "pin",
                        "draw",
                    ]
                    if e != primary
                ]
            )
            trig = rng.choice([k for k in ["death", "deploy", "kill"] if k != tr])
            line, op = effect(second, 1)
            acts.append(program(trig, op))
            lines.append(TRIGGERS[trig] + "，" + line + "。")
        trait = rng.choice(kinds[role].split())
        if trait == "smoke" and kind == "fighter":
            trait = "ambush"
        traits = [trait]
        if (
            cost >= 6
            and rng.randrange(3) == 0
            and trait not in ["blitz", "smoke", "covert"]
        ):
            traits.append("blitz" if rng.randrange(2) else "doubleStrike")
        armor = int("armor" in traits) * (1 + int(cost >= 7))
        atk = max(
            1,
            cost
            + rng.choice([-1, 0, 0, 1])
            + int(role == "rapid")
            - int(role == "hold")
            - int(kind in ("artillery", "bomber")),
        )
        hp = max(
            1,
            cost
            + 2
            + rng.choice([-1, 0, 0, 1])
            + int(role == "hold")
            - int(role == "rapid")
            - int(kind in ("bomber", "artillery"))
            - int(armor > 0),
        )
        op = max(
            0,
            int(cost >= 2)
            + int(cost >= 5)
            + int(kind in ("bomber", "artillery"))
            - int(rng.randrange(3) == 0 or fast),
        )
        if cost < 3 and op == 0 and atk > 2:
            atk = 2
        if "doubleStrike" in traits:
            atk = max(2, atk - 2)
        # Calibrated against the printed attack+defense in the old sets.
        # WWII follows the leaner Asian theater curve. High-cost cards get
        # less raw power when both a second effect and armor are present.
        if not token:
            if p["key"] == "wwii":
                tax = (
                    1
                    + int(cost >= 3 and (cost >= 4 or rng.randrange(2) == 0))
                    + int(cost >= 6)
                    + int(cost >= 7)
                )
            elif p["key"] in ["wwi", "wwiii", "three"]:
                tax = int(cost >= 2) + int(cost >= 5) + int(cost >= 8)
            else:
                tax = (
                    int(cost >= 5)
                    + int(cost >= 6)
                    + int(cost >= 7 and p["key"] == "mc")
                )
            for point in range(tax):
                if (point % 2 == 0 and hp > 1) or atk == 1:
                    hp = max(1, hp - 1)
                else:
                    atk = max(1, atk - 1)
        rule = {
            "id": cid,
            "faction": fac,
            "kind": kind,
            "cost": cost,
            "rarity": rarity(cost),
            "attack": atk,
            "health": hp,
            "operation": op,
            "traits": traits,
            "script": "\n".join(acts),
        }
        if armor:
            rule["armor"] = armor
        if token:
            rule["token"] = True
        if kw or extra:
            rule["keywords"] = {k: 1 for k in (kw, *extra) if k}
        if sig(rule) not in p["rulesSeen"]:
            break
    else:
        raise ValueError(cid)
    text = (
        "、".join(
            TRAITS[t] + (" " + str(armor) if t == "armor" else "") for t in traits
        )
        + "。"
        + "".join(lines)
    )
    return append(p, rule, name, text, group, art, alias)


def encounters(fauna):
    result = {}
    for line in (DATA / "encounters.txt").read_text().splitlines():
        if not line or line.startswith("#"):
            continue
        reference, event, text, script = line.split("|", 3)
        if ("." in reference) == fauna:
            assert reference not in result
            result[reference] = (event, text, script)
    return result


def ecology(p):
    traits = encounters(True)
    sites = {
        "主世界": ("群居", "guard"),
        "下界": ("炽行", "raid"),
        "末地": ("异界折返", "cycle"),
        "暮色森林": ("暮色", "growth"),
        "荒野": ("迁徙", "refit"),
        "冰火群岛": ("龙息", "barrage"),
        "水产养殖": ("鱼群", "relief"),
    }
    creature_roles = {
        "兽": ("幼群 追迹 成群 领地", "aid rapid grid hold"),
        "水": ("浅湾 洄游 潜流 深潮", "aid rapid stealth grid"),
        "火": ("余烬 烈焰 黑石 熔岩", "stealth rapid heavy hold"),
        "翼": ("低飞 掠影 巡空 风暴", "aid rapid air heavy"),
        "虫": ("潜伏 觅食 筑巢 群袭", "stealth rapid grow grid"),
        "甲": ("哨卫 冲撞 坚甲 铁壁", "aid rapid hold heavy"),
        "风": ("薄雾 逐风 乱流 雪暴", "stealth rapid air heavy"),
        "灵": ("游荡 伏击 回声 守夜", "aid stealth grow hold"),
        "龙": ("幼年 俯冲 鳞甲 龙威", "grow rapid hold heavy"),
    }
    tags = {
        site: keyword(p, "eco" + str(i), label, pat)
        for i, (site, (label, pat)) in enumerate(sites.items())
    }
    for index, (site, source, shape, *species) in enumerate(records("creatures.txt")):
        for animal in species:
            labels, roles = creature_roles[shape]
            for i, (tag, role) in enumerate(zip(labels.split(), roles.split())):
                cid = f"fauna.{index + 1}.{species.index(animal) + 1}.{i + 1}"
                cost = (
                    [1, 2, 4, 6][i]
                    + Random(cid).randrange(2)
                    + int(shape == "龙" and i > 0)
                )
                kind = "infantry"
                if shape in "风翼龙" and i > 0:
                    kind = "bomber" if i == 3 else "fighter"
                elif shape in "火水虫" and i == 2:
                    kind = "artillery"
                elif shape in "甲兽火水" and i >= 2:
                    kind = "tank"
                extra = ()
                if site == "末地" and role == "hold":
                    role = "grid"
                if source == "暮色森林" and i == 0:
                    extra = ("mc_dig",)
                if site == "下界" and i == 2:
                    extra = ("mc_gold",)
                if site == "末地" and i == 3:
                    extra = ("mc_echo",)
                if source == "Alex的生物" and i == 1:
                    extra = ("mc_rail",) if kind in KINDS[:2] else ("mc_vault",)
                if shape == "水" and i == 3:
                    extra = ("mc_reef",)
                special = traits.pop(animal + "." + str(i + 1), None)
                if animal == "蜜蜂" and i == 1:
                    special = (
                        "death",
                        "随机对一个敌军造成 3 伤害",
                        "damage(pick(enemies),3);",
                    )
                if animal == "狼" and i == 2:
                    special = (
                        "deploy",
                        "每有另一名群居友军，自身 +1/+1",
                        'for u in others { if has(u,"eco0") { buff(self,1,1); } }',
                    )
                if animal == "末影人" and i == 2:
                    special = (
                        "deploy",
                        "随机将一个敌军撤回手牌",
                        "recall(pick(enemies));",
                    )
                if animal == "九头蛇" and i == 3:
                    special = (
                        "turnEnd",
                        "若受伤，恢复 3 点并 +1 攻击",
                        "if self.wounded { heal(self,3); buff(self,1,0); }",
                    )
                if animal == "暮色松鼠" and i == 0:
                    special = ("deploy", "获得情报 1", "intel(me,1);")
                if animal == "潜影贝" and i == 3:
                    special = (
                        "deploy",
                        "压制前线所有敌军",
                        "for u in enemies { if u.front { pin(u); } }",
                    )
                if animal == "骨蟒" and i == 3:
                    special = (
                        "afterAttack",
                        "随机对一名受伤敌军造成 3 伤害",
                        "for u in shuffle(enemies) { if u.wounded { damage(u,3); break; } }",
                    )
                if animal == "鸸鹋" or animal == "企鹅" or animal == "走鹃":
                    kind = "infantry"
                unit(
                    p,
                    cid,
                    "overworld",
                    site,
                    animal + "·" + tag,
                    kind,
                    cost,
                    tags[site],
                    shape,
                    role,
                    source + " " + site + " " + animal,
                    extra,
                    special,
                    fast=i < 2,
                )

    assert not traits, traits


def foundation(p):
    p["renames"] = json.loads((DATA / "legacy_names.json").read_text())
    specs = {
        "machine": ("机巧", "echo", "site89", "tank", "grid"),
        "time": ("逆时", "reserve", "site00", "artillery", "aid"),
        "space": ("折叠", "vector", "site19", "tank", "hold"),
        "record": ("载体", "scout", "site89", "artillery", "aid"),
        "swarm": ("增殖", "growth", "foundation", "infantry", "grow"),
        "mind": ("感应", "pulse", "site00", "infantry", "stealth"),
        "change": ("蜕变", "rally", "site19", "infantry", "rapid"),
        "light": ("辐光", "barrage", "foundation", "bomber", "heavy"),
        "gear": ("遗物", "shield", "site89", "infantry", "grid"),
        "matter": ("异质", "armor", "site19", "tank", "hold"),
    }
    tags = {k: keyword(p, "case_" + k, v[0], v[1]) for k, v in specs.items()}
    scenes = {
        "005": (
            "deploy",
            "抑制所有有守护的敌军",
            'for u in enemies { if has(u,"guard") { suppress(u); } }',
        ),
        "006": (
            "turnEnd",
            "相邻受伤友军恢复至满防",
            "for u in neighbors(self) { if u.wounded { heal(u,u.maxDefense-u.defense); } }",
        ),
        "131": ("deploy", "获得情报 3，抽 1 张牌", "intel(me,3); draw(me,1);"),
        "860": (
            "deploy",
            "将一个随机前线敌军撤回手牌",
            "for u in shuffle(enemies) { if u.front { recall(u); break; } }",
        ),
        "004": (
            "deploy",
            "双方各随机将另一单位撤回手牌",
            "recall(pick(others)); recall(pick(enemies));",
        ),
        "003": ("allyOrder", "随机另一名友军 +1 防御", "heal(pick(others),1);"),
    }
    scenes.update(encounters(False))
    with (DATA / "anomalies.tsv").open() as f:
        for label, title, author, family, level, keys in csv.reader(f, delimiter="\t"):
            code = label[4:]
            rng = Random(label)
            badge, _, fac, kind, role = specs[family]
            cost = rng.choice(
                {
                    "safe": [1, 2, 2, 3, 4],
                    "euclid": [2, 3, 3, 4, 5, 6],
                    "keter": [4, 5, 6, 7, 8, 9],
                    "thaumiel": [6, 7, 8],
                }[level]
            )
            if "flight" in keys:
                kind = "fighter"
            if "vehicle" in keys:
                kind = "tank"
            if "building" in keys:
                kind = "artillery"
            if "animal" in keys and "flight" not in keys:
                kind = "infantry"
            if rng.randrange(4) == 0:
                role = rng.choice(
                    ["grid", "hold", "aid", "air", "heavy", "stealth", "rapid", "grow"]
                )
            unit(
                p,
                "case." + code,
                fac,
                badge,
                label,
                kind,
                cost,
                "anomaly",
                family,
                role,
                f"{label} {title} {level} {badge} {keys}",
                (tags[family],),
                scenes.pop(code, None),
            )
    assert not scenes, scenes
    for number, (code, name) in enumerate(records("teams.txt"), 1):
        label = "MTF " + code + " " + name
        rng = Random(code)
        fit = [
            ("机|鹰|蝴蝶|鹭|鸟|飞花", "fighter", "air"),
            ("守|防|军|铁|钢|锁", "tank", "hold"),
            ("猎|火|之戟|重|雷", "artillery", "heavy"),
            ("记|忘|时间|害虫|评|教授|术", "infantry", "aid"),
        ]
        kind, role = next(
            ((k, r) for pat, k, r in fit if re.search(pat, name)),
            (
                rng.choice(
                    ["infantry", "infantry", "tank", "fighter", "bomber", "artillery"]
                ),
                rng.choice(["rapid", "stealth", "aid", "grid", "heavy"]),
            ),
        )
        special = {
            "Zeta-9": (
                "enterFront",
                "压制支援线所有敌军",
                "for u in enemies { if !u.front { pin(u); } }",
            ),
            "Theta-4": (
                "turnEnd",
                "所有受伤的 MTF 友军修复 1 点",
                'for u in allies { if u.wounded && has(u,"mtf") { heal(u,1); } }',
            ),
            "Eta-5": (
                "deploy",
                "随机对一名攻击力至少 5 的敌军造成 6 伤害",
                "for u in shuffle(enemies) { if u.attack>=5 { damage(u,6); break; } }",
            ),
            "Epsilon-7": ("deploy", "令敌方随机弃 1 张牌", "discard(foe);"),
            "Beta-10": ("afterAttack", "将自身撤回手牌", "recall(self);"),
        }.get(code)
        if code == "Zeta-9":
            kind = "infantry"
        cost = {
            "Zeta-9": 3,
            "Theta-4": 3,
            "Eta-5": 6,
            "Epsilon-7": 4,
            "Beta-10": 2,
        }.get(code, rng.choice([1, 2, 2, 3, 3, 4, 4, 5, 6, 7, 8]))
        group = "国际特遣队" if code.isascii() else "中国分部特遣队"
        unit(
            p,
            "response." + str(number),
            "site03",
            group,
            label,
            kind,
            cost,
            "mtf",
            "mtf",
            role,
            "机动特遣队 " + code + " " + name + " " + group,
            ("scp_spear",) if number % 3 == 0 else (),
            special,
        )


# Each formation has a distinct job. The four columns are land, motorized,
# fire support and aviation/science. HQ and research outputs are never counted.
FORMATIONS = {
    "wwi": [
        "尖兵 工兵 搜索队 通信班 机枪组 铁丝网哨 步兵连 卫生队 骑兵队 警戒排 突击队 掷弹兵 修桥队 弹药队 战壕守军 预备旅",
        "运输马队 军列 前卫骑队 探照车 医疗车 装甲巡车 筑垒队 电台车 牵引车 侦巡车 骑枪队 救护列车 重型牵引队 指挥车 铁道兵团 铁甲列车",
        "照明组 测距组 迫击炮班 山炮队 信号站 榴弹炮 速射炮 连发炮 防空炮 野战炮兵 前沿观察所 压制炮群 要塞炮 铁路炮 围城炮队 重炮阵地",
        "观察气球 信使机 护航机 双翼侦察机 前线巡逻机 拦截机 追击机 三翼机 高空哨 截击编队 轰炸飞艇 低空突击队 夜航机 远程轰炸机 重型轰炸机 联合航空队",
    ],
    "wwii": [
        "侦察班 工兵排 向导队 救护站 野战邮局 通信兵 前哨 排障班 步兵连 伞兵团 海岸守军 突击队 近卫营 反坦克组 机械化旅 预备军",
        "巡逻车 补给车 抢修车 侦察车 指挥车 轻装甲排 自行火力组 突击车 坦克连 履带车队 中型战车 工程战车 反击群 先导战车 重装旅 装甲纵队",
        "信号组 标定班 观察所 迫击炮班 高射炮队 山炮营 速射炮 野战炮团 防线炮群 火力点 重炮连 榴弹炮队 反装甲炮 攻城炮 自行炮群 火力司令部",
        "联络机 侦察机 搜救机 试飞队 护航机 巡逻机 战斗机 夜战机 高空编队 拦截机 运输机 俯冲机 前线轰炸机 水上机 重轰编队 远程航空队",
    ],
    "wwiii": [
        "侦搜组 通信组 巡防队 医疗班 应急队 工程连 救护组 山地排 机降队 观察站 机械化营 联络官 海陆旅 救援支队 快反营 联合指挥部",
        "巡检车 补给车 侦察车 无人平台 装甲运输车 抢修车 卫星车 步战车 保障车队 装甲先锋 工程车 重型拖车 主战坦克 联合装甲队 快速纵队 机动集群",
        "雷达班 测绘组 前沿观察所 预警车 气象站 防空车 自动炮 自行榴弹炮 火力营 岸防炮队 拦截阵地 火箭炮团 防空旅 雷达网 重炮群 火力中心",
        "侦察无人机 通信中继机 轻型直升机 搜救直升机 护航机 空中加油机 预警机 巡逻机 截击机 隐身战机 无人机群 攻击直升机 多用途战机 战略运输机 远程轰炸机 航空集群",
    ],
    "three": [
        "测绘员 传信者 护理组 研究员 勘探者 导航员 维护队 记录员 译码组 冬眠者 先遣队 观测哨 远征队 驻守者 决策组 文明议会",
        "探测球 工程车 运输舱 中继车 勘探艇 小型站 轨道舱 采矿船 自律工厂 先遣舰 重型机甲 发动机 远征母舰 迁徙船坞 城市舰 行星堡垒",
        "探针 信号台 观测站 干涉仪 辐射源 阵列天线 反射镜 预警塔 辐射阵列 共振器 加速环 轨道阵地 聚焦塔 能量矩阵 引力阵列 恒星引擎",
        "微型飞行器 传输艇 中继卫星 探索船 护卫机 高空舱 穿梭机 追踪者 轨道护卫舰 星际航船 信号舰 投送艇 深空巡航舰 远航方舟 星系舰队 巡天者",
    ],
}
# Name, points, effect, target. The final clause depends on local doctrine.
PLANS = [
    ("弹药补充", 1, "友军 +2 攻击", "buff(target,2,0);", "ally"),
    ("加固", 1, "友军 +3 防御", "heal(target,3);", "ally"),
    (
        "修复",
        2,
        "修复一名友军，抽 1 张",
        "heal(target,max(0,target.maxDefense-target.defense)); draw(me,1);",
        "ally",
    ),
    (
        "掩体",
        2,
        "友军获得守护和 +2 防御",
        'grant(target,"guard"); heal(target,2);',
        "ally",
    ),
    ("换防", 2, "将一个友军撤回手牌，抽 1 张", "recall(target); draw(me,1);", "ally"),
    (
        "紧急机动",
        2,
        "友军行动费归零，获得闪击",
        'setOperation(target,0); grant(target,"blitz");',
        "ally",
    ),
    ("改装", 3, "友军 +2/+3", "buff(target,2,3);", "ally"),
    (
        "夜行",
        2,
        "友军获得隐蔽和 +1 攻击",
        'grant(target,"covert"); buff(target,1,0);',
        "ally",
    ),
    ("反冲", 3, "友军攻击翻倍", "setAttack(target,target.attack*2);", "ally"),
    (
        "重新编组",
        4,
        "重置友军行动，令其 +2/+1",
        "ready(target); buff(target,2,1);",
        "ally",
    ),
    ("定点打击", 2, "对一个敌军造成 3 伤害", "damage(target,3);", "enemy"),
    ("压制", 1, "压制一个敌军", "pin(target);", "enemy"),
    (
        "切断联络",
        2,
        "抑制一个敌军，令其攻击 -1",
        "suppress(target); buff(target,-1,0);",
        "enemy",
    ),
    ("驱逐", 3, "将一个敌军撤回手牌", "recall(target);", "enemy"),
    ("突围", 3, "对一个敌方目标造成 3 伤害", "damage(target,3);", "enemyAll"),
    ("阻滞", 2, "敌军 -2/-2", "buff(target,-2,-2);", "enemy"),
    (
        "侧击",
        4,
        "对一个敌军和其相邻单位各造成 3 伤害",
        "blast(neighbors(target),3); damage(target,3);",
        "enemy",
    ),
    ("破阵", 4, "消灭一个敌军", "destroy(target);", "enemy"),
    (
        "瓦解",
        5,
        "抑制一个敌军，对其造成 6 伤害",
        "suppress(target); damage(target,6);",
        "enemy",
    ),
    (
        "封锁",
        4,
        "将一个敌军的攻击设为 0，抽 1 张",
        "setAttack(target,0); draw(me,1);",
        "enemy",
    ),
    ("增援", 3, "抽 2 张牌", "draw(me,2);", ""),
    ("扩建", 3, "增加 1 个空点槽，抽 1 张", "slots(me,1); draw(me,1);", ""),
    ("警戒", 1, "获得情报 2，总部 +2 防御", "intel(me,2); heal(hq,2);", ""),
    ("重整", 4, "所有友军 +1/+2", "for u in allies { buff(u,1,2); }", ""),
    ("集火", 4, "对所有敌军造成 2 伤害", "blast(enemies,2);", ""),
    ("扫荡", 6, "对所有敌军造成 4 伤害", "blast(enemies,4);", ""),
    (
        "封路",
        3,
        "压制所有前线敌军，抽 1 张",
        "for u in enemies { if u.front { pin(u); } } draw(me,1);",
        "",
    ),
    ("备战", 2, "总部 +5 防御", "heal(hq,5);", ""),
    (
        "集结",
        5,
        "所有友军 +2 攻击并获得闪击",
        'for u in allies { buff(u,2,0); grant(u,"blitz"); }',
        "",
    ),
    (
        "清场",
        6,
        "消灭所有受伤敌军",
        "for u in enemies { if u.wounded { destroy(u); } }",
        "",
    ),
]
TRAPS = [
    ("警报", "enemyAttack", "敌军攻击", "pin(source);", "压制攻击者", 2),
    ("伏线", "enemyAttack", "敌军攻击", "damage(source,3);", "对攻击者造成 3 伤害", 2),
    (
        "紧急救护",
        "enemyAttack when !target.hq",
        "友军被攻击",
        "heal(target,4);",
        "被攻击者 +4 防御",
        2,
    ),
    (
        "伪装阵地",
        "enemyAttack when target.hq",
        "总部被攻击",
        "cancel();",
        "取消攻击",
        2,
    ),
    (
        "临阵反制",
        "enemyAttack when !target.hq",
        "友军被攻击",
        "buff(target,2,2);",
        "被攻击者 +2/+2",
        2,
    ),
    (
        "路障",
        "enemyMarch",
        "敌军进入前线",
        "pin(source); damage(source,2);",
        "压制该单位并对其造成 2 伤害",
        2,
    ),
    ("反突入", "enemyMarch", "敌军进入前线", "recall(source);", "撤回该单位", 3),
    (
        "拦阻",
        "enemyMarch",
        "敌军进入前线",
        "blast(enemies,2);",
        "对所有敌军造成 2 伤害",
        3,
    ),
    (
        "信号中断",
        'enemyPlay when playedKind=="order"',
        "敌方打出指令",
        "cancel();",
        "取消指令",
        3,
    ),
    (
        "暗哨",
        'enemyPlay when playedKind!="order"',
        "敌方打出单位",
        "draw(me,2);",
        "抽 2 张牌",
        2,
    ),
    (
        "断后",
        'enemyPlay when playedKind!="order"',
        "敌方打出单位",
        "cancel();",
        "取消部署",
        4,
    ),
    ("备用通道", "hqHurt", "友方总部受伤", "heal(hq,4);", "总部 +4 防御", 2),
    (
        "回击",
        "hqHurt",
        "友方总部受伤",
        "damage(enemyHQ,3);",
        "对敌方总部造成 3 伤害",
        2,
    ),
    (
        "抢修预案",
        'enemyPlay when playedKind=="order"',
        "敌方打出指令",
        "heal(hq,3); draw(me,1);",
        "总部 +3 防御，抽 1 张",
        2,
    ),
]


def doctrine(pattern):
    if pattern == "resistance":
        return "共御", "shield"
    return "", pattern


def conditional(kw, desc, seed):
    value = Random(seed).choice(
        ["hit", "pay", "intel", "wall", "slow", "pin", "help", "draw"]
    )
    t, body = effect(value, 2 if value in ("wall", "intel") else 1)
    if value == "help":
        t = "随机一个友军 +1/+1"
        body = "buff(pick(allies),1,1);"
    return (
        "有" + desc + "友军时，" + t,
        'for member in allies { if has(member,"' + kw + '") { ' + body + " break; } }",
    )


def research(p, fac, group, stem, cid, index, kw, desc, scifi):
    opts = []
    for n in range(2):
        tag = cid + ".p" + str(n)
        if n == 0:
            name = (
                stem
                + (["·观测母舰", "·轨道壁垒"] if scifi else ["·先遣纵队", "·机动要塞"])[
                    index
                ]
            )
            unit(
                p,
                tag,
                fac,
                group,
                name,
                ["fighter", "tank"][index],
                5 + index,
                kw,
                "craft",
                ("air", "hold")[index],
                token=True,
            )
        else:
            name = (
                stem
                + (["·相位重启", "·星云坍缩"] if scifi else ["·战地整编", "·全线反攻"])[
                    index
                ]
            )
            body, line = [
                (
                    'for u in allies { buff(u,2,2); grant(u,"'
                    + kw
                    + '"); } draw(me,2);',
                    "所有友军 +2/+2 并获得" + desc + "，抽 2 张牌。",
                ),
                (
                    'blast(enemies,4); for u in allies { if has(u,"'
                    + kw
                    + '") { buff(u,2,1); } }',
                    "对所有敌军造成 4 伤害，" + desc + "友军 +2/+1。",
                ),
            ][index]
            r = {
                "id": tag,
                "faction": fac,
                "kind": "order",
                "cost": 5 + index,
                "rarity": "standard",
                "token": True,
                "script": program("deploy", body),
            }
            append(p, r, name, line, group, "science")
        opts.append((tag, name))
    abilities = [
        {
            "program": {"trigger": "deploy", "branch": "choice", "skill": name},
            "effects": [
                {"type": "create", "selector": {"target": "self"}, "token": tag}
            ],
        }
        for tag, name in opts
    ]
    rule = {
        "id": cid,
        "faction": fac,
        "kind": "order",
        "cost": 2 + index,
        "rarity": "special",
        "abilities": abilities,
    }
    return append(
        p,
        rule,
        stem + ("·前沿开发" if not index else "·战略开发"),
        "开发，选择「" + opts[0][1] + "」或「" + opts[1][1] + "」加入手牌。",
        group,
        "science",
    )


def theater(p):
    era = p["key"]
    cosmic = era == "three"
    highlights = {}
    for entry in (DATA / "leads.txt").read_text().splitlines():
        if entry and not entry.startswith("#"):
            slot, unit_name, text, code = entry.split("|", 3)
            highlights[slot] = (unit_name, ("deploy", text, code))
    assert len(highlights) == 52
    for series, code, faction, hq, badge, trait, *labels in records("fronts.txt"):
        if series != era:
            continue
        fid = code if era == "wwii" and code in ["china", "japan"] else era + "_" + code
        prefix = era + "." + code
        if fid != code:
            p["factions"].append(
                {
                    "id": fid,
                    "name": faction if cosmic else p["title"] + "·" + faction,
                    "hq": prefix + ".base",
                    "title": hq,
                    "theme": badge,
                }
            )
        display, pattern = doctrine(trait)
        desc = display or badge
        key = keyword(p, fid + "_line", desc, pattern)
        # Ten formations. Cost rises inside each formation from scout to anchor.
        for j, loc in enumerate(labels):
            family = [0, 1, 2, 3, 0, 0, 2, 1, 3, 3][j]
            jobs = FORMATIONS[era][family].split()
            assert len(jobs) == 16, jobs
            for k, job in enumerate(jobs):
                cid = f"{prefix}.u{16 * j + k + 1:03}"
                kind = KINDS[family] if family != 3 or k < 10 else "bomber"
                if era == "wwi" and family == 1 and k < 3:
                    kind = "infantry"
                cost = [1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 5, 5, 6, 6, 7, 8][k]
                if k == 15:
                    cost += j % 3
                roles = [
                    "stealth aid hold aid grid stealth rapid grow hold rapid air grid heavy hold grow heavy",
                    "rapid aid grid stealth aid rapid hold heavy aid stealth rapid hold grid grow rapid heavy",
                    "aid stealth heavy hold grid heavy stealth air heavy hold aid heavy grid grow heavy heavy",
                    "aid grid hold stealth air aid air rapid stealth rapid aid heavy air grid heavy heavy",
                ]
                role = roles[family].split()[k]
                # Give the second air arm its own jobs, even in a single faction.
                if j == 9 and k < 10:
                    kind = "bomber" if k % 2 else "fighter"
                label = loc + "·" + job
                feature = None
                if j == 0 and k == 12:
                    label, feature = highlights[prefix]
                row = unit(
                    p,
                    cid,
                    fid,
                    faction,
                    label,
                    kind,
                    cost,
                    key,
                    kind,
                    role,
                    " ".join([p["title"], faction, hq, loc, job]),
                    fast=k <= 1,
                    special=feature,
                )
                if trait == "resistance" and k % 3 == 0:
                    level = 1 + int(k >= 10)
                    row["rule"]["resistance"] = level
                    row["text"] = f"抵抗{level}、" + row["text"]
                    row["rule"].setdefault("traits", []).append("resistance")
                    row["rule"]["health"] = max(
                        row["rule"]["health"], row["rule"]["resistance"] + 1
                    )
        for is_counter, lines in [(False, PLANS), (True, TRAPS)]:
            for k, plan in enumerate(lines):
                for i in (0, 1):
                    cid = (
                        prefix
                        + (".r" if is_counter else ".o")
                        + str(k * 2 + i + 1).zfill(2)
                    )
                    if is_counter:
                        title, event, when, code_, body, price = plan
                        line = when + "时，" + body
                        target = ""
                    else:
                        title, price, line, code_, target = plan
                        event = "deploy"
                    # Paired tactics: the first rewards a specialist. The other
                    # is a larger commitment, rewarding one already at the front.
                    extra, addon = conditional(key, desc, cid)
                    if i == 1:
                        line2, op2 = effect(
                            ["intel", "wall", "hit", "slow", "draw", "pay"][k % 6],
                            2 if k % 6 < 2 else 1,
                        )
                        extra = extra.replace(
                            "有" + desc + "友军时", "前线有" + desc + "友军时"
                        )
                        addon = addon.replace(
                            "if has(member,", "if member.front && has(member,"
                        )
                        line += "，" + line2
                        code_ += " " + op2
                        price += 1
                    script = ("target " + target + ";\n" if target else "") + program(
                        event, code_ + " " + addon
                    )
                    rule = {
                        "id": cid,
                        "faction": fid,
                        "kind": "counter" if is_counter else "order",
                        "cost": price,
                        "rarity": rarity(price),
                        "script": script,
                    }
                    loc = labels[(k % 5 if not i else 5 + k % 5)]
                    if cosmic:
                        title = {
                            "弹药补充": "能量补给",
                            "掩体": "偏转护罩",
                            "改装": "重构",
                            "定点打击": "定向辐射",
                            "反冲": "反物质",
                            "集火": "辐射风暴",
                            "断后": "事件视界",
                            "伪装阵地": "光学迷彩",
                            "反突入": "坐标偏转",
                            "修复": "自我修复",
                            "临阵反制": "超弦回声",
                            "火力": "星火",
                            "紧急救护": "冷冻复苏",
                            "夜行": "暗面飞行",
                            "压制": "引力井",
                            "增援": "深空数据",
                            "重整": "轨道变换",
                            "警报": "外星信号",
                            "清场": "空间跌落",
                        }.get(title, title)
                    label = loc + "·" + title
                    if label in p["names"]:
                        label = faction + "·" + label
                    append(
                        p,
                        rule,
                        label,
                        line + "。" + extra + "。",
                        faction,
                        "counter" if is_counter else "order",
                        " ".join([p["title"], faction, loc]),
                    )
        for i in range(2):
            research(
                p,
                fid,
                faction,
                labels[3 + i],
                prefix + ".study" + str(i + 1),
                i,
                key,
                desc,
                cosmic,
            )


def starter(p, title, fac, items):
    rnd = Random(title)
    entries = [
        c["rule"]
        for c in items
        if c["rule"]["faction"] == fac and not c["rule"].get("token")
    ]
    rnd.shuffle(entries)
    counts = Counter()

    def take(candidates, n):
        for r in candidates:
            if n <= 0:
                break
            if r["id"] in counts:
                continue
            counts[r["id"]] += 1
            n -= 1

    troops = [r for r in entries if r["kind"] in KINDS]
    troops.sort(key=lambda r: not r["id"].endswith(".u013"))
    for lo, hi, qty in [(1, 2, 7), (3, 4, 8), (5, 6, 5), (7, 12, 3)]:
        take([r for r in troops if lo <= r["cost"] <= hi], qty)
    take([r for r in entries if r.get("abilities")], 2)
    take([r for r in entries if r["kind"] == "order" and r["cost"] <= 3], 6)
    take([r for r in entries if r["kind"] == "order" and r["cost"] > 3], 4)
    take([r for r in entries if r["kind"] == "counter"], 4)
    while counts.total() < 39:
        last = counts.total()
        for r in entries:
            if counts.total() == 39:
                break
            if counts[r["id"]] < (1 if r["rarity"] == "elite" else 2):
                counts[r["id"]] += 1
        assert counts.total() > last, (title, fac, len(entries))
    p["decks"].append(
        {
            "name": "starter." + p["key"] + ".atlas" + str(len(p["decks"]) + 1),
            "title": title,
            "faction": fac,
            "copies": counts,
        }
    )


def write(key):
    p = new_pack(key)
    if key == "scp":
        foundation(p)
    elif key == "mc":
        ecology(p)
    else:
        theater(p)
    cards = p["cards"]
    if key == "scp":
        for f, title in [
            ("site03", "特遣队档案"),
            ("site19", "隔离区"),
            ("site00", "时间管理局"),
            ("site89", "项目研究室"),
            ("foundation", "异常生态"),
        ]:
            starter(p, title, f, cards)
        starter(
            p,
            "中国分部行动",
            "site03",
            [x for x in cards if x["group"] == "中国分部特遣队"],
        )
    elif key == "mc":
        for site in dict.fromkeys(x["group"] for x in cards):
            starter(
                p,
                site + "生物群",
                "overworld",
                [x for x in cards if x["group"] == site],
            )
    else:
        for f in dict.fromkeys(x["rule"]["faction"] for x in cards):
            rows = [x for x in cards if x["rule"]["faction"] == f]
            starter(
                p,
                ("" if key == "three" else p["title"] + "·")
                + rows[0]["group"]
                + "·"
                + rows[0]["name"].split("·")[0],
                f,
                rows,
            )
    n = sum(not r["rule"].get("token") for r in cards)
    assert (
        n
        == {
            "scp": 1592,
            "mc": 1000,
            "wwi": 2500,
            "wwii": 3000,
            "wwiii": 4000,
            "three": 3500,
        }[key]
    )
    assert len({sig(c["rule"]) for c in cards}) == len(cards), key
    if key == "mc":
        assert len({c["name"].split("·")[0] for c in cards}) == 250
    if key == "scp":
        labels = [*p["renames"].values(), *(r["name"] for r in cards)]
        assert len(labels) == len(set(labels))
        assert all(
            re.fullmatch(r"SCP-\d+(?:-\d+)?|MTF [A-Za-z一-龥]+-\d+ \S+", v)
            for v in labels
        )
        assert sum(c["name"].startswith("SCP-") for c in cards) == 1500
    for k in ["names", "ids", "rulesSeen"]:
        del p[k]
    p["added"] = n
    p["summary"] = (
        f"新增 {n} 张可组牌和 {len(p['decks'])} 套预组。"
        + {
            "mc": "包含主世界、下界、末地、暮色森林、Alex 的生物、冰火传说和水产养殖。",
            "scp": "1500 个编号项目、92 支机动特遣队。SCP 衍生内容以 CC BY-SA 3.0 共享。",
            "wwii": "原中国与日本，保留亚洲战场，扩展欧洲和美洲战区。",
            "wwi": "第一次世界大战，十国阵营。",
            "wwiii": "架空现代战场，十六国阵营。",
            "three": "以三体系列等十四本科幻作品为灵感的非官方扩展。",
        }[key]
    )
    p["summary"] = "油画版 · " + p["summary"]
    (OUT / (key + ".json")).write_text(
        json.dumps(p, ensure_ascii=False, separators=(",", ":"))
    )
    print(
        key,
        n,
        len(cards) - n,
        len(p["decks"]),
        "decks",
        len({sig(c["rule"]) for c in cards}),
        "rule profiles",
    )
    return p


if __name__ == "__main__":
    for key in MANIFEST:
        write(key)
