// Deterministic 1.2.0 overlay. Read only unless a NEW output path is supplied.
// Keep the 1.1 files intact: old archives, saves and deck codes depend on them.
import 'dart:io';

import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';

import 'build_japan.dart' show require, release;

const sourceDir = 'sources/deepshawn/1.2.0';
const archive = 'mods/deepshawn/1.2.0.kpack';
const _presets = 'assets/presets.json';

Object? _read(String name) =>
    readJson(File('$sourceDir/$name.json').readAsBytesSync());
List<Json> rows(String name) => (_read(name) as List).map(asJson).toList();

KPack buildAsia(KPack previous) {
  final oldProfile = ModProfile.read(previous);
  require(
    previous.id == 'deepshawn' && oldProfile.version == '1.1.0',
    'Wrong parent archive',
  );
  final profile = ModProfile(
    id: previous.id,
    title: oldProfile.title,
    author: oldProfile.author,
    version: '1.2.0',
    summary:
        '亚洲战场 · 6 个主阵营与 10 个纯盟国，528 张可组牌，25 套预组。日本新增低费先遣与反抵抗指令，自愿参军改为 5 费。',
  )..validate();
  final locale = {...previous.locales['zh_CN']!, ...profile.strings};
  final cards = {...previous.rules.cards};
  final factions = {...previous.rules.factions};
  final styles = {...previous.appearances};
  final assets = {
    for (final e in previous.files.entries)
      if (e.key.startsWith('assets/')) e.key: e.value,
  };
  assets.remove('assets/appearance.json');

  // Only a numeric field may change on these four existing prints.
  final edits = <String, String>{
    'china.volunteer': 'cost',
    'japan.rifle38': 'operation',
    'japan.bicycle': 'health',
    'japan.gun92': 'operation',
  };
  for (final delta in rows('tuning')) {
    final id = delta['id'] as String;
    final field = edits.remove(id);
    final before = cards[id]!.toJson();
    require(
      field != null &&
          delta.length == 2 &&
          delta[field] is int &&
          before[field] != delta[field],
      'Unexpected 1.1 edit: $id',
    );
    cards[id] = CardDef.fromJson({...before, ...delta});
  }
  require(edits.isEmpty, 'Missing tuning entries: $edits');

  for (final row in rows('factions')) {
    final f = Faction.fromJson(row);
    require(!factions.containsKey(f.id), 'Duplicate faction: ${f.id}');
    factions[f.id] = f;
    locale['name.${f.id}'] = row['name'] as String;
    locale['theme.${f.id}'] = row['theme'] as String;
    styles[f.id] = Appearance(color: row['color'] as int);
    final icon = 'insignia/${f.id}.png';
    assets['assets/$icon'] = File('$sourceDir/$icon').readAsBytesSync();
  }

  final references = asJson(_read('references'));
  final seenNames = previous.rules.cards.keys.map(previous.name).toSet();
  final pages =
      Directory('$sourceDir/cards')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .map((f) => f.uri.pathSegments.last.split('.').first)
          .toList()
        ..sort();
  require(
    pages.length == 17 && pages.toSet().length == 17,
    'Incomplete atlas set',
  );
  for (final page in pages) {
    final artwork = 'ap-$page.webp';
    final items = rows('cards/$page');
    require(
      RegExp(r'^[a-z]+$').hasMatch(page) && items.length == 16,
      'Bad sheet: $page',
    );
    assets['assets/art/$artwork'] = File('$sourceDir/art/$artwork')
        .readAsBytesSync();
    for (final (i, row) in items.indexed) {
      final c = CardDef.fromJson(asJson(row['rule']));
      final id = c.id;
      final title = row['name'] as String;
      require(
        id.startsWith('${c.faction}.') &&
            !cards.containsKey(id) &&
            !factions.containsKey(id) &&
            seenNames.add(title) &&
            CardLinter.validLabel(title) &&
            row['art'] == '$page/$i',
        'Bad ID, name or art: $id',
      );
      final source = asJson(references[row['ref']]);
      final link = Uri.parse(source['url'] as String);
      require(
        link.scheme == 'https' &&
            link.host.isNotEmpty &&
            (source['title'] as String).trim().isNotEmpty &&
            (row['history'] as String).trim().isNotEmpty,
        'Missing history: $id',
      );
      locale['name.$id'] = title;
      locale['text.$id'] = row['text'] as String;
      cards[id] = c;
      styles[id] = Appearance(
        art: artwork,
        columns: 4,
        rows: 4,
        index: i,
        zoom: 1.055,
        foil: c.rarity == Rarity.elite,
      );
    }
  }
  final rules = RuleBook(
    cards: cards.values,
    factions: factions.values,
    keywords: [
      ...previous.rules.definitions.values,
      ...rows('keywords').map(ScriptKeyword.fromJson),
    ],
  );
  final errors = const CardLinter().check(rules).where((e) => e.isError);
  require(errors.isEmpty, errors.join('\n'));

  final starters = (readJson(assets[_presets]!) as List).map(asJson).toList();
  for (final d in rows('presets')) {
    final key = d['name'] as String;
    require(
      key.startsWith('starter.asia') &&
          !locale.containsKey(key) &&
          (d['guide'] as String).trim().isNotEmpty,
      'Bad preset: $key',
    );
    locale[key] = d['title'] as String;
    starters.add({
      for (final field in ['name', 'faction', 'ally', 'copies'])
        if (d.containsKey(field)) field: d[field],
    });
  }
  assets[_presets] = jsonBytes(starters);
  final pack = KPack.create(
    id: profile.id,
    rules: rules,
    appearances: styles,
    locales: {'zh_CN': locale},
    assets: assets,
  );
  for (final f in factions.values) {
    FactionProfile.read(pack, f).validate();
  }
  final decks = presets(pack, strict: true);
  require(
    decks.length == 25 && decks.map((d) => d.name).toSet().length == 25,
    'Missing or repeated preset',
  );
  for (final d in [...presets(previous, strict: true), ...decks]) {
    final restored = Deck.fromCode(d.code, rules);
    require(
      restored.cards.join(',') == d.cards.join(',') &&
          restored.faction == d.faction &&
          restored.partner(rules) == d.partner(rules),
      'Deck code regression: ${d.name}',
    );
  }
  return pack;
}

void main(List<String> args) {
  if (args.length > 1) throw ArgumentError('Expected [new-output.kpack]');
  final prev = KPack.decode(File(release).readAsBytesSync());
  final bytes = buildAsia(prev).encode();
  if (args.isEmpty) {
    require(
      hashBytes(bytes) == hashBytes(File(archive).readAsBytesSync()),
      'Source mismatch for $archive',
    );
    stdout.writeln('Asia source and 1.2.0 match byte for byte.');
  } else {
    final output = File(args.single)..createSync(exclusive: true);
    output.writeAsBytesSync(bytes, flush: true);
    stdout.writeln('${output.path} ${bytes.length} bytes ${hashBytes(bytes)}');
  }
}
