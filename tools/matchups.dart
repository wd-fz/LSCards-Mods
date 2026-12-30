// Run the pinned game's real engine with only the information shown to a
// player. Swap complete decks (including the pilot) on identical shuffle
// seeds, so each side sees each opening seat equally often.
import 'dart:convert';
import 'dart:io';

import 'package:lscards/ai/opponent.dart';
import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';
import 'package:lscards/pack/official_catalog.dart';

List<Deck> readExtra(String path, RuleBook rules) {
  final rows = jsonDecode(File(path).readAsStringSync()) as List;
  return [
    for (final row in rows.map(asJson))
      Deck(row['name'] as String, row['faction'] as String, [
        for (final e in asJson(row['copies']).entries)
          ...List.filled(e.value as int, e.key),
      ])..validate(rules),
  ];
}

void main(List<String> args) {
  if (args.length < 3 || args.length > 6) {
    throw ArgumentError(
      'Expected stock.kpack mod.kpack pairs '
      '[start=0] [officer|veteran|cadet] [extra-presets.json]',
    );
  }
  final stock = KPack.decode(File(args[0]).readAsBytesSync());
  final pack = stock.withMod(
    KPack.decode(File(args[1]).readAsBytesSync()).restoreStockAssets(stock),
  );
  final pairs = int.parse(args[2]);
  final start = args.length < 4 ? 0 : int.parse(args[3]);
  if (pairs < 1 || start < 0) throw ArgumentError('Bad sample range');
  final level = args.length < 5
      ? Difficulty.officer
      : Difficulty.values.byName(args[4]);
  final all = [
    ...presets(pack, strict: true),
    if (args.length == 6) ...readExtra(args[5], pack.rules),
  ];
  if (all.map((d) => d.name).toSet().length != all.length ||
      all.any((d) => d.name.contains(RegExp(r'[,\r\n]')))) {
    throw ArgumentError('Need unique CSV-safe deck names');
  }
  final left = all.where((d) => d.faction == 'japan').toList();
  final right = all.where((d) => d.faction == 'china').toList();
  if (left.isEmpty || right.isEmpty) throw StateError('No opposing decks');
  final game = GameEngine(pack.rules);
  final pilot = Opponent(pack.rules, level: level);
  final clock = Stopwatch()..start();
  var wins = 0, games = 0;
  stdout.writeln(
    'level,start,pairs,japan,china,jpFirstWins,jpSecondWins,totalTurns,totalActions',
  );
  for (final jp in left) {
    for (final cn in right) {
      var first = 0, second = 0, turns = 0, actions = 0;
      for (var i = start; i < start + pairs; i++) {
        final seed = 12345 + i * 977;
        for (final side in Side.values) {
          final a = side == Side.a ? jp : cn;
          final b = side == Side.a ? cn : jp;
          var s = game.start(a.loadout, b.loadout, seed: seed);
          while (s.phase != Phase.finished && s.revision < 600) {
            final action = pilot.choose(game.view(s, s.active));
            final result = game.apply(s, s.active, action);
            if (!result.accepted) {
              throw StateError(
                '${a.name} v ${b.name} seed $seed action '
                '${s.revision}: ${action.toJson()} ${result.events.last.code}',
              );
            }
            s = result.state;
          }
          if (s.winner == null) {
            throw StateError('Unfinished ${a.name} v ${b.name} seed $seed');
          }
          if (s.winner == side) {
            if (side == Side.a) {
              first++;
            } else {
              second++;
            }
          }
          turns += s.turn;
          actions += s.revision;
        }
      }
      wins += first + second;
      games += 2 * pairs;
      stdout.writeln(
        '${level.name},$start,$pairs,${jp.name},${cn.name},$first,$second,$turns,$actions',
      );
    }
  }
  stderr.writeln(
    'Japan $wins/$games = ${(100 * wins / games).toStringAsFixed(2)}%, '
    '${clock.elapsed.inMilliseconds} ms',
  );
}
