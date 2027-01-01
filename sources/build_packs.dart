// Run from the repository root with the release client's package config.
// Defaults to a read-only check. Use --write for an unpublished release.
import 'dart:io';

import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';

const version = '1.0.0';
void check(bool ok, String message) {
  if (!ok) throw FormatException(message);
}

KPack build(String id, Set<int> seen) {
  final dir = 'sources/$id/$version';
  List<Json> rows(String section) =>
      (readJson(File('$dir/$section.json').readAsBytesSync()) as List)
          .map(asJson)
          .toList();
  final meta = asJson(readJson(File('mods/$id/mod.json').readAsBytesSync()));
  final profile = ModProfile(
    id: id,
    title: meta['title'] as String,
    author: meta['author'] as String,
    version: version,
    summary: meta['summary'] as String,
  )..validate();
  final cards = <CardDef>[];
  final factions = <Faction>[];
  final styles = <String, Appearance>{};
  final text = profile.strings;
  final decks = rows('presets');
  final cells = <String>{};
  final pictures = <String>{};
  for (final f in rows('factions')) {
    final key = f['id'] as String;
    factions.add(Faction(key, f['hq'] as String));
    text['name.$key'] = f['name'] as String;
    text['theme.$key'] = f['theme'] as String;
    styles[key] = Appearance(color: f['color'] as int);
  }
  for (final item in rows('cards')) {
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
    final art = item['art'] as String;
    check(
      RegExp(
            '^$id-[0-9]{2}/([0-9]|1[0-5])'
            r'$',
          ).hasMatch(art) &&
          cells.add(art),
      'Invalid or repeated cell $art',
    );
    final file = art.split('/').first + '.webp';
    pictures.add(file);
    styles[card.id] = Appearance(
      art: file,
      columns: 4,
      rows: 4,
      index: int.parse(art.split('/').last),
      zoom: 1.015,
      foil: card.rarity == Rarity.elite,
    );
    text['name.' + card.id] = item['name'] as String;
    text['text.' + card.id] = item['text'] as String;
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
        'Invalid generated form for ' + card.id,
      );
      styles[form.id] = styles[card.id]!;
      text['name.' + form.id] = entry['name'] as String;
      text['text.' + form.id] = entry['text'] as String;
      cards.add(form);
    }
  }
  for (final deck in decks) {
    text[deck['name'] as String] = deck.remove('title') as String;
  }
  final rules = RuleBook(
    factions: factions,
    cards: cards,
    keywords: rows('keywords').map(ScriptKeyword.fromJson),
  );
  final pack = KPack.create(
    id: id,
    rules: rules,
    locales: {'zh_CN': text},
    appearances: styles,
    assets: {
      'assets/presets.json': jsonBytes(decks),
      for (final file in pictures)
        'assets/art/$file': File('$dir/art/$file').readAsBytesSync(),
      for (final f in factions)
        'assets/insignia/' + f.id + '.png': File(
          '$dir/insignia/' + f.id + '.png',
        ).readAsBytesSync(),
    },
  );
  for (final f in factions) {
    FactionProfile.read(pack, f).validate();
    check(decks.any((d) => d['faction'] == f.id), 'No starter for ' + f.id);
  }
  return pack;
}

void verify(KPack base, KPack mod) {
  final id = mod.id;
  final mixed = base.withMod(mod);
  final original = presets(base, strict: true);
  final decks = presets(mod, strict: true);
  check(
    decks.length == (id == 'mc' ? 3 : 8) &&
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
      'Missing art or name for ' + card.id,
    );
  }
  for (final d in [...original, ...decks]) {
    final decoded = Deck.fromCode(d.code, mixed.rules);
    check(
      decoded.cards.join(',') == d.cards.join(',') &&
          decoded.faction == d.faction &&
          decoded.ally == d.ally,
      'Failed deck round trip for ' + d.name,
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
  final seen = <int>{};
  for (final id in ['mc', 'scp']) {
    final pack = build(id, seen);
    final bytes = pack.encode();
    final archive = File('mods/$id/$version.kpack');
    final mod = KPack.decode(bytes);
    verify(base, mod);
    if (args.isNotEmpty) {
      archive.writeAsBytesSync(bytes);
    } else {
      check(
        hashBytes(archive.readAsBytesSync()) == hashBytes(bytes),
        'Source mismatch in $id',
      );
    }
    final n = mod.rules.cards.values.where((c) => c.collectible).length;
    print(
      '$id $n collectible, ' +
          bytes.length.toString() +
          ' bytes, ' +
          mod.rulesHash,
    );
  }
  check(seen.length == 368, 'Incomplete manuscript');
}
