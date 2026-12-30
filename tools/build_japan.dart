// Rebuild the 1.1.0 overlay using the published client. The archive we
// inherit from also provides all unchanged art, including the two HQs.
import 'dart:io';

import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';

const sourceDir = 'sources/deepshawn/1.1.0';
const release = 'mods/deepshawn/1.1.0.kpack';
const prior = 'mods/deepshawn/1.0.1.kpack';
const _decks = 'assets/presets.json';

void require(bool ok, String why) {
  if (!ok) throw FormatException(why);
}

List<Json> rows(String name) =>
    (readJson(File('$sourceDir/$name.json').readAsBytesSync()) as List)
        .map(asJson)
        .toList();

KPack buildJapan(KPack base) {
  const profile = ModProfile(
    id: 'deepshawn',
    title: '中国与日本',
    author: 'DeepShawn',
    version: '1.1.0',
    summary: '中日各 130 张可组牌 · 七套预组 · 日本篇重制',
  );
  profile.validate();
  // Never ship inactive legacy training/replay patches with changed rules.
  final locale = {
    for (final e in base.locales['zh_CN']!.entries)
      if (!e.key.startsWith('training.') && !e.key.startsWith('ui.steps.'))
        e.key: e.value,
    ...profile.strings,
  };
  final cards = {...base.rules.cards};
  final styles = {...base.appearances};
  final seen = <String>{}, names = <String>{}, cells = <String>{};
  for (final row in rows('cards')) {
    final c = CardDef.fromJson(asJson(row['rule']));
    final id = c.id;
    final old = cards[id];
    require(
      c.faction == 'japan' && c.kind != CardKind.headquarters && seen.add(id),
      'Invalid replacement $id',
    );
    if (old != null) {
      require(
        old.faction == c.faction &&
            old.collectible &&
            c.collectible &&
            old.kind == c.kind &&
            old.rarity == c.rarity &&
            base.name(id) == row['name'],
        'Deck break: $id',
      );
      require(
        canonicalJson(old.toJson()) != canonicalJson(c.toJson()),
        'No change to Japanese rules: $id',
      );
    } else {
      require(
        id.startsWith('japan.') && row['art'] != null,
        'Missing art: $id',
      );
    }
    final name = row['name'] as String;
    require(name.trim().isNotEmpty && names.add(name), 'Bad name: $id');
    final reference = Uri.parse(row['ref'] as String);
    require(
      (row['history'] as String).trim().isNotEmpty &&
          reference.scheme == 'https' &&
          reference.host.isNotEmpty,
      'Missing reference: $id',
    );
    cards[id] = c;
    locale['name.$id'] = name;
    locale['text.$id'] = row['text'] as String;
    if (row['art'] case final String cell) {
      final parts = cell.split('/');
      require(
        RegExp(r'^[a-z]+/([0-9]|1[0-5])$').hasMatch(cell) && cells.add(cell),
        'Bad or reused atlas cell: $cell',
      );
      styles[id] = Appearance(
        art: 'jp-${parts.first}.webp',
        columns: 4,
        rows: 4,
        index: int.parse(parts.last),
        zoom: 1.055,
        foil: c.rarity == Rarity.elite,
      );
    }
  }
  require(seen.length == 139 && cells.length == 96, 'Incomplete Japan set');
  final rules = RuleBook(
    cards: cards.values,
    factions: base.rules.factions.values,
    keywords: base.rules.definitions.values,
  );
  for (final c in rules.cards.values.where(
    (c) => c.faction == 'japan' && c.kind != CardKind.headquarters,
  )) {
    require(seen.contains(c.id), 'Missing card: ${c.id}');
  }
  for (final nation in ['china', 'japan']) {
    require(
      rules.cards.values
              .where((c) => c.faction == nation && c.collectible)
              .length ==
          130,
      'Wrong collectible count: $nation',
    );
  }
  final errors = const CardLinter().check(rules).where((d) => d.isError);
  require(errors.isEmpty, errors.join('\n'));
  final decks = [
    for (final d in (readJson(base.files[_decks]!) as List).map(asJson))
      if (d['faction'] == 'china') d,
  ];
  for (final d in rows('presets')) {
    final key = d['name'] as String;
    require(
      RegExp(r'^starter\.japan[1-4]$').hasMatch(key) &&
          !decks.any((p) => p['name'] == key),
      'Duplicate or invalid starter $key',
    );
    locale[key] = d['title'] as String;
    decks.add({'name': key, 'faction': 'japan', 'copies': d['copies']});
  }
  final pack = KPack.create(
    id: profile.id,
    rules: rules,
    appearances: styles,
    locales: {'zh_CN': locale},
    assets: {
      for (final file in base.files.entries)
        if (file.key.startsWith('assets/art/')) file.key: file.value,
      for (final art in styles.values.map((s) => s.art).toSet())
        if (art.startsWith('jp-'))
          'assets/art/$art': File('$sourceDir/art/$art').readAsBytesSync(),
      _decks: jsonBytes(decks),
    },
  );
  final starters = presets(pack, strict: true);
  require(starters.length == 7, 'Expected seven starters');
  for (final d in [...presets(base, strict: true), ...starters]) {
    final decoded = Deck.fromCode(d.code, pack.rules);
    require(
      decoded.cards.join(',') == d.cards.join(',') &&
          decoded.faction == d.faction,
      'Deck code changed: ${d.name}',
    );
  }
  return pack;
}

void main(List<String> args) {
  if (args.length > 1) throw ArgumentError('Expected [new-output.kpack]');
  final bytes = buildJapan(KPack.decode(File(prior).readAsBytesSync()))
      .encode();
  if (args.isEmpty) {
    require(
      hashBytes(File(release).readAsBytesSync()) == hashBytes(bytes),
      'Source does not match $release',
    );
    stdout.writeln('Japan source and 1.1.0 match byte for byte.');
    return;
  }
  final output = File(args.single)..createSync(exclusive: true);
  output.writeAsBytesSync(bytes, flush: true);
  stdout.writeln('${output.path} ${bytes.length} bytes ${hashBytes(bytes)}');
}
