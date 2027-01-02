// Exercise both mods in the release engine, including the base set.
import 'dart:io';

import 'package:lscards/ai/opponent.dart';
import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/network/envelope.dart';
import 'package:lscards/pack/kpack.dart';

import 'build_packs.dart' show check, version;

part 'check_effects.dart';
part 'check_projects.dart';
part 'check_keywords.dart';

KPack read(String path) => KPack.decode(File(path).readAsBytesSync());

MatchState table(RuleBook rules, CardDef card) {
  final mc = card.faction == 'overworld';
  final hq = rules[rules.primary(card.faction).hq];
  final troop = rules[mc ? 'mc.c268' : 'scp.c012'];
  final other = rules[mc ? 'mc.c270' : 'scp.c019'];
  final deck = [
    for (int i = 0; i < 12; i++) ...[
      troop.id,
      other.id,
      mc ? 'mc.c313' : 'scp.c065',
      mc ? 'mc.c326' : 'scp.c127',
    ],
  ];
  return MatchState(
    a: Commander(
      faction: hq.faction,
      credits: 24,
      capacity: 24,
      hand: [card.id, troop.id],
      deck: deck,
    ),
    b: Commander(faction: hq.faction, hand: [troop.id, other.id], deck: deck),
    pieces: [
      Piece.deploy(1, Side.a, hq, 0),
      Piece.deploy(2, Side.b, hq, 0),
      Piece.deploy(3, Side.a, troop, 1, fresh: false),
      Piece.deploy(4, Side.b, other, 1, fresh: false),
    ],
    phase: Phase.battle,
    turn: 7,
    nextUid: 5,
    rng: 1939,
  );
}

MatchState step(GameEngine engine, MatchState state, GameAction action) {
  final t = engine.apply(state, state.active, action);
  check(
    t.accepted,
    'Rejected ${canonicalJson(action.toJson())} ${t.events.map((e) => e.code).join(',')} in ${state.a.hand.join(',')}',
  );
  return t.state;
}

void exercise(KPack mod, KPack pack) {
  final rules = pack.rules;
  final engine = GameEngine(rules);
  final choices = <int, List<int>>{
    110: [163, 218],
    127: [91, 186],
    163: [185, 184],
    218: [365, 241],
    186: [92, 214],
    214: [93, 239],
    239: [94, 240, 103],
    134: [99, 189],
    189: [100, 215],
    215: [101, 244],
    262: [257, 263],
    263: [258, 265],
    265: [259, 266],
    266: [260, 267],
    326: [357, 358],
    358: [355, 359],
    359: [356, 360],
  };
  final transformations = {309: 292, 352: 351, 353: 354};
  String id(int i) => '${mod.id}.c${i.toString().padLeft(3, '0')}';
  int moves = 0;
  for (final card in mod.rules.cards.values) {
    if (card.kind == CardKind.headquarters) continue;
    final index = int.tryParse(card.id.split('.c').last);
    var state = table(rules, card);
    if (index == 212) {
      state = state.copyWith(
        pieces: [
          for (final u in state.pieces)
            if (u.owner == Side.a) u.copyWith(health: u.health - 1) else u,
        ],
      );
    }
    final plays = engine
        .view(state, Side.a)
        .legal
        .whereType<Play>()
        .where((p) => p.index == 0);
    check(plays.isNotEmpty, 'No legal play for ${card.id}');
    final rewards = <String>{};
    for (final play in plays) {
      final after = step(engine, state, play);
      moves++;
      if (index == 212) {
        final hq = after.piece(1)!;
        final unit = after.piece(3)!;
        check(
          (hq.health == hq.maxHealth && unit.health == unit.maxHealth - 1) ||
              (unit.health == unit.maxHealth && hq.health == hq.maxHealth - 1),
          'Panacea must repair exactly one group',
        );
        rewards.add(hq.health == hq.maxHealth ? 'hq' : 'unit');
      }
      if (choices.containsKey(index)) {
        check(play.option != null, 'No choice on ${card.id}');
        rewards.addAll(after.a.hand.where((s) => s != state.a.hand.last));
      }
      if (transformations.containsKey(index)) {
        var next = after;
        for (int n = 1; n <= 6; n++) {
          next = step(engine, next, const EndTurn());
          check(
            next.piece(5)?.cardId ==
                (n == 6 ? id(transformations[index]!) : card.id),
            'Wrong transformation on ${card.id} at $n',
          );
        }
        if (index != 309) {
          check(
            next.piece(5)?.attack == 99 && next.piece(5)?.health == 99,
            'Incomplete mechanical transformation',
          );
        }
      }
    }
    if (index == 212) check(rewards.length == 2, 'Missing repair option');
    if (choices[index] case final expected?) {
      check(
        rewards.length == expected.length &&
            expected.map(id).every(rewards.contains),
        'Wrong research outputs for ${card.id} ${rewards.join(',')}',
      );
    }
  }
  if (mod.id == 'mc') {
    // Hit the opposing villager with dragon breath. The regular draw at
    // the front of the deck must stay there while the golem is fetched.
    var before = table(rules, rules[id(317)]);
    before = before.copyWith(
      b: before.b.copyWith(deck: [id(270), id(285)]),
      pieces: [
        for (final u in before.pieces)
          if (u.uid == 4) Piece.deploy(4, Side.b, rules[id(268)], 1) else u,
      ],
    );
    final hit = step(engine, before, const Play(0, target: 4));
    check(
      hit.b.hand.last == id(285) && hit.b.deck.single == id(270),
      'Villager did not fetch an iron golem',
    );
    before = table(rules, rules[id(344)]);
    before = before.copyWith(
      pieces: [
        before.piece(1)!,
        before.piece(2)!,
        Piece.deploy(3, Side.a, rules[id(295)], 1),
      ],
    );
    for (final health in [4, 2, 0]) {
      before = before.copyWith(
        a: before.a.copyWith(hand: [id(344)], credits: 24),
      );
      before = step(engine, before, const Play(0));
      final children = before.pieces.where((u) => u.uid > 2);
      check(
        children.length ==
                (health == 4
                    ? 2
                    : health == 2
                    ? 4
                    : 0) &&
            children.every((u) => u.health == health && u.attack == health),
        'Bad Slime split at $health',
      );
    }
  }
  stdout.writeln('${mod.id} $moves legal plays checked');
}

// Serialize the actual player actions and replay them with a separate engine.
void runStarters(KPack mod, KPack pack) {
  final decks = presets(mod, strict: true);
  final engine = GameEngine(pack.rules);
  final peer = GameEngine(pack.rules);
  final bot = Opponent(pack.rules);
  for (final (index, deck) in decks.indexed) {
    final rival = decks[(index + 1) % decks.length];
    var state = engine.start(deck.loadout, rival.loadout, seed: 810 + index);
    var replica = peer.start(deck.loadout, rival.loadout, seed: 810 + index);
    while (state.phase != Phase.finished && state.revision < 500) {
      final move = bot.choose(engine.view(state, state.active));
      final message = ActionEnvelope(
        matchId: deck.faction,
        sequence: state.revision,
        beforeHash: state.hash,
        playerId: state.active,
        action: move,
      );
      final copy = ActionEnvelope.fromJson(
        asJson(readJson(jsonBytes(message.toJson()))),
      );
      check(
        copy.beforeHash == replica.hash &&
            copy.playerId == replica.active &&
            copy.sequence == replica.revision,
        'Out of sync in ${deck.name}',
      );
      state = step(engine, state, move);
      replica = step(peer, replica, copy.action);
    }
    check(
      replica.hash == state.hash && state.phase == Phase.finished,
      'Incomplete game for ${deck.name}',
    );
    stdout.writeln([
      deck.name,
      rival.name,
      state.turn,
      state.revision,
      state.winner,
    ]);
  }
}

void main(List<String> args) {
  final root = args.isEmpty ? '.validator' : args.single;
  final base = read('$root/assets/harbor.kpack');
  for (final id in ['mc', 'scp']) {
    final mod = read('mods/$id/$version.kpack');
    final combined = base.withMod(mod);
    checkEffects(mod, combined.rules);
    checkProjects(mod, combined.rules);
    checkKeywords(mod, combined.rules);
    exercise(mod, combined);
    runStarters(mod, combined);
  }
}
