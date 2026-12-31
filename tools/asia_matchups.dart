// Evaluate paired seats with normal client loadouts and public player views.
// CSV counts are from the left deck's perspective. Early pressure is sampled
// immediately before it ends its third turn (or on an earlier win/loss).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:lscards/ai/opponent.dart';
import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';
import 'package:lscards/pack/official_catalog.dart';

import 'matchups.dart' show readExtra;

// Two isolated experimental controls. Nothing is written back to either pack.
RuleBook formerPrice(RuleBook rules) {
  final card = rules['china.volunteer'];
  if (card.cost != 5) throw StateError('Expected the 5K print');
  return RuleBook(
    cards: [
      for (final c in rules.cards.values)
        if (c.id == card.id)
          CardDef.fromJson({...c.toJson(), 'cost': 2})
        else
          c,
    ],
    factions: rules.factions.values,
    keywords: rules.definitions.values,
  );
}

Deck ordinaryOrders(Deck deck, RuleBook rules) {
  const swaps = {
    'japan.cutWire': 'japan.map',
    'japan.crossSmoke': 'japan.moon',
    'japan.crossfire': 'japan.naval',
    'japan.nightScreen': 'japan.plot',
    'japan.railStrike': 'japan.longLance',
  };
  final changed = deck.cards.map((id) {
    final other = swaps[id] ?? id;
    if (rules[id].kind != rules[other].kind ||
        rules[id].cost != rules[other].cost) {
      throw StateError('Non-matching control for $id');
    }
    return other;
  });
  if (!swaps.keys.every(deck.cards.contains)) {
    throw StateError('Incomplete control');
  }
  return deck.copyWith(name: '同费对照', cards: changed)..validate(rules);
}

void main(List<String> args) {
  if (args.length != 6 && !(args.length == 7 && args.last == 'cost2')) {
    throw ArgumentError(
      'stock.kpack mod.kpack match-list.json officer|veteran start pairs [cost2]',
    );
  }
  final base = KPack.decode(File(args[0]).readAsBytesSync());
  final mod = KPack.decode(File(args[1]).readAsBytesSync());
  final pack = base.withMod(mod.restoreStockAssets(base));
  final rules = args.length == 7 ? formerPrice(pack.rules) : pack.rules;
  final config = asJson(jsonDecode(File(args[2]).readAsStringSync()));
  final level = Difficulty.values.byName(args[3]);
  final start = int.parse(args[4]);
  final n = int.parse(args[5]);
  if (start < 0 || n <= 0) throw ArgumentError('Bad seed range');
  final available = [
    ...presets(mod, strict: true),
    ...readExtra('tests/fixtures/japan/challenge.json', rules),
  ];
  final decks = {for (final d in available) d.name: d};
  if (decks.length != available.length) throw StateError('Duplicate title');
  if (config.containsKey('同费对照')) {
    decks['同费对照'] = ordinaryOrders(decks['分割战线']!, rules);
  }
  final engine = GameEngine(rules);
  final ai = Opponent(rules, level: level);
  final watch = Stopwatch()..start();
  var games = 0;
  stdout.writeln(
    'level,start,pairs,left,right,firstWins,secondWins,front3,hqLoss3,turns,actions',
  );
  for (final row in config.entries) {
    final left = decks[row.key]!;
    for (final name in (row.value as List).cast<String>()) {
      final right = decks[name]!;
      var first = 0, second = 0, holds = 0, loss = 0, turns = 0, actions = 0;
      for (var i = start; i < start + n; i++) {
        final seed = 12345 + 977 * i;
        for (final side in Side.values) {
          final a = side == Side.a ? left : right;
          final b = side == Side.a ? right : left;
          var s = engine.start(a.loadout, b.loadout, seed: seed);
          var sampled = false;
          void sample() {
            if (s.front == side) holds++;
            final hp = s.piece(side == Side.a ? 2 : 1)?.health ?? 0;
            loss += max(0, 20 - max(0, hp));
            sampled = true;
          }

          while (s.phase != Phase.finished && s.revision < 600) {
            final action = ai.choose(engine.view(s, s.active));
            if (!sampled &&
                action is EndTurn &&
                s.active == side &&
                s.turn >= 5) {
              sample();
            }
            final r = engine.apply(s, s.active, action);
            if (!r.accepted) {
              throw StateError(
                '${a.name} v ${b.name} seed=$seed step=${s.revision} ${action.toJson()} ${r.events.last.code}',
              );
            }
            s = r.state;
          }
          if (s.winner == null) {
            throw StateError(
              'Did not finish: ${a.name} v ${b.name} seed=$seed',
            );
          }
          if (!sampled) sample();
          if (s.winner == side) {
            if (side == Side.a) {
              first++;
            } else {
              second++;
            }
          }
          turns += s.turn;
          actions += s.revision;
          games++;
        }
      }
      stdout.writeln(
        '${level.name},$start,$n,${left.name},$name,$first,$second,$holds,$loss,$turns,$actions',
      );
    }
  }
  stderr.writeln('$games games in ${watch.elapsed.inSeconds} seconds');
}
