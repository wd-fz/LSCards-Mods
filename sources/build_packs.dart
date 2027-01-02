// Run from the repository root with the release client's package config.
// Defaults to a read-only check. Use --write for an unpublished release.
import 'dart:io';

import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';

const originalVersion = '1.0.0';
const version = '1.1.0';
void check(bool ok, String message) {
  if (!ok) throw FormatException(message);
}

KPack build(String id, String release, Set<int> seen) {
  final dir = 'sources/$id/$originalVersion';
  final extra = 'sources/$id/$release';
  final expanded = release != originalVersion;
  // Read the original manuscript and art in place. No copied or rewritten
  // assets from earlier packs are needed to build an expansion.

  List<Json> rows(String section, {bool newer = false}) => (readJson(
    File('${newer ? extra : dir}/$section.json').readAsBytesSync(),
  ) as List).map(asJson).toList();
  final meta = asJson(readJson(File('mods/$id/mod.json').readAsBytesSync()));
  final profile = ModProfile(
    id: id,
    title: meta['title'] as String,
    author: meta['author'] as String,
    version: release,
    summary: expanded
        ? meta['summary'] as String
        : File('$dir/summary.txt').readAsStringSync().trim(),
  )..validate();
  final cards = <CardDef>[];
  final factions = <Faction>[];
  final styles = <String, Appearance>{};
  final text = profile.strings;
  final decks = [
    ...rows('presets'),
    if (expanded) ...rows('presets', newer: true),
  ];
  final cells = <String>{};
  final pictures = <String>{};
  for (final f in rows('factions')) {
    final key = f['id'] as String;
    factions.add(Faction(key, f['hq'] as String));
    text['name.$key'] = f['name'] as String;
    text['theme.$key'] = f['theme'] as String;
    styles[key] = Appearance(color: f['color'] as int);
  }
  final originals = rows('cards');
  for (final item in originals) {
    final no = item['no'] as int;
    final card = CardDef.fromJson(asJson(item['rule']));
    final number = no.toString().padLeft(3, '0');
    final isMC =
        no == 8 || (no >= 268 && no <= 350) || (no >= 355 && no <= 360);
    check(
      seen.add(no) &&
          no >= 0 &&
          no < 368 &&
          (id == 'mc') == isMC &&
          card.id == '$id.c$number',
      'Incorrect or duplicate manuscript entry $no',
    );
    check((no < 9) == (card.kind == CardKind.headquarters), 'HQ mismatch $no');
  }
  final names = <String>{};
  for (final item in [
    ...originals,
    if (expanded) ...rows('cards', newer: true),
  ]) {
    final card = CardDef.fromJson(asJson(item['rule']));
    final added = !item.containsKey('no');
    check(
      names.add(item['name'] as String) || !added,
      'Duplicate name on ${card.id}',
    );
    check(
      !styles.containsKey(card.id) && card.id.startsWith('$id.'),
      'Duplicate or invalid ID ${card.id}',
    );
    final art = item['art'] as String;
    final prefix = added ? '$id-x' : '$id-';
    check(
      RegExp(
            '^$prefix[0-9]{2}/([0-9]|1[0-5])'
            r'$',
          ).hasMatch(art) &&
          cells.add(art),
      'Invalid or repeated cell $art',
    );
    final file = '${art.split('/').first}.webp';
    pictures.add(file);
    styles[card.id] = Appearance(
      art: file,
      columns: 4,
      rows: 4,
      index: int.parse(art.split('/').last),
      zoom: 1.015,
      foil: card.rarity == Rarity.elite,
    );
    text['name.${card.id}'] = item['name'] as String;
    text['text.${card.id}'] = item['text'] as String;
    cards.add(card);
    // Generated board forms reuse the source card's picture. They have no
    // manuscript number, cannot enter decks and have their own triggers.
    for (final entry in (item['forms'] as List? ?? const []).map(asJson)) {
      final form = CardDef.fromJson(asJson(entry['rule']));
      check(
        form.id.startsWith('$id.') &&
            !styles.containsKey(form.id) &&
            form.token &&
            form.kind.isUnit &&
            form.faction == card.faction,
        'Invalid generated form for ${card.id}',
      );
      styles[form.id] = styles[card.id]!;
      text['name.${form.id}'] = entry['name'] as String;
      text['text.${form.id}'] = entry['text'] as String;
      cards.add(form);
    }
  }
  for (final deck in decks) {
    text[deck['name'] as String] = deck.remove('title') as String;
  }
  final rules = RuleBook(
    factions: factions,
    cards: cards,
    keywords: [
      ...rows('keywords'),
      if (expanded) ...rows('keywords', newer: true),
    ].map(ScriptKeyword.fromJson),
  );
  if (expanded) {
    final chapters = rows('chapters', newer: true);
    final projects = <String>{};
    for (final chapter in chapters) {
      final project = chapter['project'] as String;
      final keyword = chapter['keyword'] as String;
      final prefix = '$id.${chapter['id']}.';
      final group = cards.where((c) => c.id.startsWith(prefix));
      final starter = decks.singleWhere(
        (d) => d['name'] == 'starter.$id.${chapter['id']}',
      );
      check(
        projects.add(project) &&
            group.where((c) => c.collectible).length ==
                (id == 'mc' ? 32 : 40) &&
            group
                    .singleWhere((c) => c.collectible && c.options.isNotEmpty)
                    .id ==
                project &&
            rules.definitions.containsKey(keyword) &&
            group.any((c) => c.keywords.containsKey(keyword)) &&
            starter['faction'] == chapter['faction'] &&
            text[starter['name']] == chapter['title'] &&
            asJson(starter['copies'])[project] == 2,
        'Chapter disagrees with card or starter data: $project',
      );
    }
    check(projects.length == (id == 'mc' ? 12 : 8), 'Missing chapter in $id');
  }
  final pack = KPack.create(
    id: id,
    rules: rules,
    locales: {'zh_CN': text},
    appearances: styles,
    assets: {
      'assets/presets.json': jsonBytes(decks),
      for (final file in pictures)
        'assets/art/$file': File(
          '${file.startsWith('$id-x') ? extra : dir}/art/$file',
        ).readAsBytesSync(),
      for (final f in factions)
        'assets/insignia/${f.id}.png': File('$dir/insignia/${f.id}.png')
            .readAsBytesSync(),
    },
  );
  for (final f in factions) {
    FactionProfile.read(pack, f).validate();
    check(decks.any((d) => d['faction'] == f.id), 'No starter for ${f.id}');
  }
  return pack;
}

/// The client prints every entry of [CardDef.keywords] above the card text.
/// Listing the same keyword in the opening sentence would show it twice.
void checkPrintedKeywords(KPack pack) {
  for (final card in pack.rules.cards.values) {
    final text = pack.lookup('text.${card.id}') ?? '';
    final opening = text
        .split(RegExp('[。\n]'))
        .first
        .split('、')
        .map((word) => word.trim())
        .toSet();
    for (final MapEntry(:key, :value) in card.keywords.entries) {
      final keyword = pack.rules.definitions[key]!;
      check(
        !opening.contains(keyword.name) &&
            !opening.contains(keyword.label(value)),
        'Keyword ${keyword.name} is printed twice on ${card.id}',
      );
    }
  }
}

void verify(KPack base, KPack mod, bool expanded) {
  final id = mod.id;
  checkPrintedKeywords(mod);
  final mixed = base.withMod(mod);
  final original = presets(base, strict: true);
  final decks = presets(mod, strict: true);
  check(
    decks.length ==
            (expanded ? (id == 'mc' ? 15 : 16) : (id == 'mc' ? 3 : 8)) &&
        presets(mixed, strict: true).length == decks.length + original.length,
    'Lost a preset in $id',
  );
  check(
    mixed.rules.cards.length ==
        base.rules.cards.length + mod.rules.cards.length,
    'Stock conflict in $id',
  );
  for (final card in mod.rules.cards.values) {
    check(
      mixed.artwork(card.id) != null &&
          mixed.name(card.id) == mod.name(card.id),
      'Missing art or name for ${card.id}',
    );
  }
  for (final d in [...original, ...decks]) {
    final decoded = Deck.fromCode(d.code, mixed.rules);
    check(
      decoded.cards.join(',') == d.cards.join(',') &&
          decoded.faction == d.faction &&
          decoded.ally == d.ally,
      'Failed deck round trip for ${d.name}',
    );
  }
}

void main(List<String> args) {
  if (args.isNotEmpty && args.join(' ') != '--write') {
    throw ArgumentError('Expected [--write]');
  }
  final base = KPack.decode(
    File('.validator/assets/harbor.kpack').readAsBytesSync(),
  );
  for (final release in [originalVersion, version]) {
    final expanded = release == version;
    final seen = <int>{};
    for (final id in ['mc', 'scp']) {
      final pack = build(id, release, seen);
      final bytes = pack.encode();
      final archive = File('mods/$id/$release.kpack');
      final mod = KPack.decode(bytes);
      verify(base, mod, expanded);
      if (args.isNotEmpty && expanded) {
        archive.writeAsBytesSync(bytes);
      } else {
        check(
          hashBytes(archive.readAsBytesSync()) == hashBytes(bytes),
          'Source mismatch in $id',
        );
      }
      final n = mod.rules.cards.values.where((c) => c.collectible).length;
      check(
        n == (expanded ? (id == 'mc' ? 462 : 538) : (id == 'mc' ? 78 : 218)),
        'Collectible count for $id',
      );
      stdout.writeln(
        '$id $release $n collectible, ${bytes.length} bytes, ${mod.rulesHash}',
      );
    }
    check(seen.length == 368, 'Incomplete manuscript');
  }
}
