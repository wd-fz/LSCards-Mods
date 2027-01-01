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
        if (e.key.startsWith('assets/') && e.key != 'assets/appearance.json')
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
  var cell = 0;
  void picture(CardDef c) {
    if (!art) return;
    final file = '$key-v${(cell ~/ 64).toString().padLeft(3, '0')}.webp';
    assets.putIfAbsent(
      'assets/art/$file',
      () => File('$out/$file').readAsBytesSync(),
    );
    styles[c.id] = Appearance(
      art: file,
      columns: 8,
      rows: 8,
      index: cell % 64,
      zoom: 1.02,
      foil: c.rarity == Rarity.elite,
    );
    cell++;
  }

  for (final row in (p['cards'] as List).map(asJson)) {
    final c = CardDef.fromJson(asJson(row['rule']));
    cards.add(c);
    locales['name.${c.id}'] = row['name'] as String;
    locales['text.${c.id}'] = row['text'] as String;
    locales['alias.${c.id}'] = row['alias'] as String;
    picture(c);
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
    picture(card);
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
    final pack = KPack.decode(bytes);
    stdout.writeln(
      '$key ${pack.rules.cards.length} cards, ${presets(pack, strict: true).length} decks, ${bytes.length} bytes',
    );
    File('$out/$key${art ? "" : ".probe"}.kpack').writeAsBytesSync(bytes);
  }
}
