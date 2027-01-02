// Run from the mods repository root with the capacity branch's package config.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:lscards/core/core.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';

const out = 'draft/collection';
const keys = ['scp', 'mc', 'wwii', 'wwi', 'wwiii', 'three'];
Json data(String key) =>
    asJson(jsonDecode(File('$out/$key.json').readAsStringSync()));
KPack readPack(String path) => KPack.decode(File(path).readAsBytesSync());
void require(bool value, String reason) {
  if (!value) throw StateError(reason);
}

const kindNames = {
  CardKind.headquarters: '总部',
  CardKind.infantry: '步兵',
  CardKind.tank: '坦克',
  CardKind.artillery: '炮兵',
  CardKind.fighter: '战斗机',
  CardKind.bomber: '轰炸机',
  CardKind.order: '指令',
  CardKind.counter: '反制',
};

/// Tells apart cards that share a title, for example SCP-166（4K 衍生步兵）.
String cardReference(CardDef c, String name) =>
    '$name（${c.cost}K ${c.token ? '衍生' : ''}${kindNames[c.kind]}）';

/// Cards whose title also belongs to another card in the same pack.
List<CardDef> sharedNames(
  Iterable<CardDef> cards,
  String Function(String id) name,
) {
  final groups = <String, List<CardDef>>{};
  for (final c in cards) {
    groups.putIfAbsent(name(c.id), () => []).add(c);
  }
  return [
    for (final group in groups.values)
      if (group.length > 1) ...group,
  ];
}

/// Whether the rules of [c] create, summon or otherwise name card [id].
bool refersTo(CardDef c, String id) =>
    c.id != id &&
    RegExp('"${RegExp.escape(id)}\\\\?"').hasMatch(jsonEncode(c.toJson()));

KPack build(String key, {required bool art}) {
  final p = data(key);
  final profile = ModProfile(
    id: p['id'] as String,
    title: p['title'] as String,
    version: p['version'] as String,
    author: 'DeepShawn',
    summary: p['summary'] as String,
  )..validate();
  final path = p['base'] as String;
  final old = path.isEmpty ? null : readPack(path);
  final locales = <String, String>{
    ...?old?.locales['zh_CN'],
    ...profile.strings,
  };
  final factions = <Faction>[...?old?.rules.factions.values];
  final styles = <String, Appearance>{...?old?.appearances};
  final assets = <String, Uint8List>{
    if (old != null)
      for (final e in old.files.entries)
        if (e.key.startsWith('assets/') &&
            e.key != 'assets/appearance.json' &&
            !e.key.startsWith('assets/art/'))
          e.key: e.value,
  };
  if (key == 'scp') {
    final entries = File('sources/atlas/data/anomalies.tsv').readAsLinesSync();
    assets['assets/credits.json'] = jsonBytes({
      'adaptation':
          'DeepShawn · SCP 基金会同人卡牌，新增规则和图形均为游戏改编。项目名称及机动特遣队设定来自基金会网站。',
      'license': 'https://creativecommons.org/licenses/by-sa/3.0/',
      'teams': [
        'https://scp-wiki-cn.wikidot.com/task-forces',
        'https://scp-wiki-cn.wikidot.com/task-forces-cn',
        'https://scp-wiki.wikidot.com/task-forces-complete-list',
      ],
      'credits': '创建账号取自 scp-data.tedivm.com。共同作者、译者及修订记录请查看条目署名和历史。',
      'projects': [
        for (final e in entries.map((v) => v.split('\t')))
          {
            'id': e[0],
            'title': e[1],
            'creator': e[2],
            'source': 'https://scp-wiki.wikidot.com/${e[0].toLowerCase()}',
            'translation':
                'https://scp-wiki-cn.wikidot.com/${e[0].toLowerCase()}',
          },
      ],
      'legacy': asJson(p['renames']),
      'localCallsigns': ['Epsilon-22 信标', 'Sigma-56 行星仪', 'Tau-777 终点站'],
    });
  }
  final decks = <dynamic>[
    if (old != null) ...readJson(assets['assets/presets.json']!) as List,
  ];
  final names = <String, String>{};
  for (final e in asJson(p['renames']).entries) {
    final prior = old!.name(e.key);
    final name = e.value as String;
    locales['name.${e.key}'] = name;
    if (prior != name) {
      locales['alias.${e.key}'] = prior;
      names[prior] = name;
    }
  }
  // Replace exact references once. Never rewrite substrings of another ID.
  if (names.isNotEmpty) {
    final byLength = names.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    final regex = RegExp(
      '(?:${byLength.map(RegExp.escape).join('|')})(?![0-9-])',
    );
    locales.updateAll(
      (k, v) => k.startsWith('text.')
          ? v.replaceAllMapped(regex, (m) => names[m[0]]!)
          : v,
    );
  }
  final cards = <CardDef>[
    if (old != null)
      for (final c in old.rules.cards.values)
        c.abilities.any(
              (a) => a.branch == Branch.choice && names.containsKey(a.skill),
            )
            ? c.copyWith(
                abilities: [
                  for (final a in c.abilities)
                    if (a.branch == Branch.choice && names.containsKey(a.skill))
                      a.copyWith(skill: names[a.skill])
                    else
                      a,
                ],
              )
            : c,
  ];
  for (final row in (p['cards'] as List).map(asJson)) {
    final c = CardDef.fromJson(asJson(row['rule']));
    cards.add(c);
    locales['name.${c.id}'] = row['name'] as String;
    locales['text.${c.id}'] = row['text'] as String;
    locales['alias.${c.id}'] = row['alias'] as String;
  }
  // A renamed card may now share its title with another one. Say which card an
  // effect refers to. The title and its search alias stay the same.
  for (final shared in sharedNames(cards, (id) => locales['name.$id']!)) {
    final name = locales['name.${shared.id}']!;
    final bare = RegExp('${RegExp.escape(name)}(?![0-9（-])');
    for (final c in cards.where((c) => refersTo(c, shared.id))) {
      locales.update(
        'text.${c.id}',
        (text) => text.replaceAll(bare, cardReference(shared, name)),
      );
    }
  }
  const colors = [
    0x405c78,
    0x50765e,
    0x965446,
    0x426b77,
    0x684d75,
    0x755b3e,
    0x47587b,
    0x426159,
    0x984956,
    0x386376,
    0x66527d,
    0x496e72,
    0x8b5c47,
    0x41597b,
    0x5f6149,
    0x444a65,
  ];
  for (final (i, f) in (p['factions'] as List).map(asJson).indexed) {
    final id = f['id'] as String;
    final hq = f['hq'] as String;
    factions.add(Faction(id, hq));
    locales['name.$id'] = f['name'] as String;
    locales['theme.$id'] = f['theme'] as String;
    locales['name.$hq'] = f['title'] as String;
    locales['text.$hq'] = '';
    styles[id] = Appearance(color: colors[i]);
    final card = CardDef(
      id: hq,
      faction: id,
      kind: CardKind.headquarters,
      health: 20,
    );
    cards.add(card);
    if (art) {
      assets['assets/insignia/$id.png'] = File('$out/$id.png')
          .readAsBytesSync();
    }
  }
  for (final d in (p['decks'] as List).map(asJson)) {
    locales[d['name'] as String] = d.remove('title') as String;
    decks.add(d);
  }
  assets['assets/presets.json'] = jsonBytes(decks);
  final rules = RuleBook(
    factions: factions,
    cards: cards,
    keywords: [
      ...?old?.rules.definitions.values,
      ...(p['keywords'] as List).map((k) => ScriptKeyword.fromJson(asJson(k))),
    ],
  );
  // Include the entire inherited roster, even noncollectible forms and HQs.
  // The original engine is the source of truth for card identity and order.
  final plan = [
    for (final c in cards)
      {
        'id': c.id,
        'name': locales['name.${c.id}'],
        'alias': locales['alias.${c.id}'] ?? '',
        'faction': c.faction,
        'kind': c.kind.name,
        'rarity': c.rarity.name,
        'cost': c.cost,
        'text': locales['text.${c.id}'] ?? '',
      },
  ];
  if (!art) {
    for (final c in cards) {
      styles.remove(c.id);
    }
    File('$out/$key.paint.json').writeAsBytesSync(jsonBytes(plan));
  } else {
    final input = File('$out/$key.paint.json').readAsBytesSync();
    require(
      hashBytes(input) == hashBytes(jsonBytes(plan)),
      'Stale card list: $key',
    );
    final index = asJson(
      jsonDecode(File('$out/$key.oil.json').readAsStringSync()),
    );
    final cells = (index['cells'] as List).map(asJson).toList();
    final sheets = (index['sheets'] as List).map(asJson).toList();
    require(
      index['source'] == hashBytes(input) && cells.length == cards.length,
      'Stale atlas: $key',
    );
    for (final (i, c) in cards.indexed) {
      final sheet = i ~/ 64;
      final file = '$key-oil-${sheet.toString().padLeft(3, '0')}.webp';
      require(
        cells[i]['id'] == c.id && cells[i]['motif'] != null,
        'Wrong cell: ${c.id}',
      );
      assets.putIfAbsent('assets/art/$file', () {
        final bytes = File('$out/$file').readAsBytesSync();
        require(
          sheets[sheet]['sha'] == hashBytes(bytes),
          'Wrong illustration sheet: $file',
        );
        return bytes;
      });
      styles[c.id] = Appearance(
        art: file,
        columns: 8,
        rows: 8,
        index: i % 64,
        zoom: 1.015,
        vignette: 0.11,
        foil: styles[c.id]?.foil ?? c.rarity == Rarity.elite,
      );
    }
  }
  // Faction portraits in the original China/Japan release refer to sheets
  // replaced above. Use each HQ cell, keeping the faction's original tint.
  for (final f in factions) {
    final portrait = styles[f.id];
    if (portrait == null || portrait.art.isEmpty) continue;
    final hq = styles[f.hq];
    styles[f.id] = hq == null
        ? Appearance(color: portrait.color)
        : hq.copyWith(color: portrait.color, foil: portrait.foil);
  }
  final pack = KPack.create(
    id: profile.id,
    rules: rules,
    locales: {'zh_CN': locales},
    appearances: styles,
    assets: assets,
  );
  require(
    presets(pack, strict: true).length == decks.length,
    '$key missing presets',
  );
  return pack;
}

void main(List<String> args) {
  final art = !args.contains('--probe');
  final selected = keys.where(args.contains);
  for (final key in selected.isEmpty ? keys : selected) {
    stdout.writeln('building $key');
    final result = build(key, art: art);
    final bytes = result.encode();
    require(bytes.length <= 24 * 1024 * 1024, 'Archive above 24 MiB: $key');
    final pack = KPack.decode(bytes);
    stdout.writeln(
      '$key ${pack.rules.cards.length} cards, ${presets(pack, strict: true).length} decks, ${bytes.length} bytes',
    );
    File('$out/$key${art ? "" : ".probe"}.kpack').writeAsBytesSync(bytes);
  }
}
