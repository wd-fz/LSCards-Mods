// Multi-pack loading was introduced by LSCards 1.19.0.
// Use that checkout's package_config and pass its directory as the argument.
import 'dart:io';

import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';

import 'build_packs.dart' show check, version;
import 'check_play.dart' show read, checkEffects, checkProjects, checkKeywords;

void main(List<String> args) {
  final base = read('${args.single}/assets/harbor.kpack');
  final mods = [
    for (final id in ['mc', 'scp']) read('mods/$id/$version.kpack'),
  ];
  final mixed = base.withMods(mods);
  final reversed = base.withMods(mods.reversed);
  check(
    mixed.networkRulesHash == reversed.networkRulesHash,
    'Different hashes after reversing load order',
  );
  final decks = presets(mixed, strict: true);
  final ids = <String>{};
  for (final pack in [base, ...mods]) {
    for (final c in pack.rules.cards.values) {
      check(
        ids.add(c.id) &&
            mixed.name(c.id) == pack.name(c.id) &&
            mixed.rules.cards.containsKey(c.id),
        'Card lost or overwritten: ${c.id}',
      );
    }
    for (final deck in presets(pack, strict: true)) {
      check(
        decks.any(
          (d) =>
              d.name == deck.name && d.cards.join(',') == deck.cards.join(','),
        ),
        'Starter lost: ${deck.name}',
      );
    }
  }
  for (final mod in mods) {
    checkEffects(mod, mixed.rules);
    checkProjects(mod, mixed.rules);
    checkKeywords(mod, mixed.rules);
  }
  stdout.writeln([
    mixed.rules.cards.length,
    decks.length,
    mixed.networkRulesHash,
  ]);
}
