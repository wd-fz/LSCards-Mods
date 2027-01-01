// Paired seats, same seeds, release AI and the unmodified legacy presets.
import 'dart:io';

import 'package:lscards/ai/opponent.dart';
import 'package:lscards/core/core.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';

import 'build_packs.dart' show check, version;
import 'check_play.dart' show read, step;

void main(List<String> args) {
  final root = args.isEmpty ? '.validator' : args.single;
  final base = read('$root/assets/harbor.kpack');
  stdout.writeln('pack,deck,wins,losses,draws,turns,games');
  for (final id in ['mc', 'scp']) {
    final pack = read('mods/$id/$version.kpack');
    final rules = base.withMod(pack).rules;
    final old = presets(read('mods/$id/1.0.0.kpack'), strict: true);
    final engine = GameEngine(rules);
    final bot = Opponent(rules);
    for (final deck in presets(pack, strict: true)) {
      if (old.any((other) => other.name == deck.name)) continue;
      var wins = 0, losses = 0, turns = 0;
      const pairs = 8;
      for (var i = 0; i < pairs; i++) {
        final rival = old[i % old.length];
        for (final seat in Side.values) {
          final first = seat == Side.a;
          var state = engine.start(
            (first ? deck : rival).loadout,
            (first ? rival : deck).loadout,
            seed: 2501 + i,
          );
          while (state.phase != Phase.finished && state.revision < 500) {
            state = step(
              engine,
              state,
              bot.choose(engine.view(state, state.active)),
            );
          }
          check(state.phase == Phase.finished, 'Stalled game for ${deck.name}');
          if (state.winner == seat) wins++;
          if (state.winner == seat.other) losses++;
          turns += state.turn;
        }
      }
      stdout.writeln(
        [
          id,
          deck.name,
          wins,
          losses,
          2 * pairs - wins - losses,
          turns,
          2 * pairs,
        ].join(','),
      );
    }
  }
}
