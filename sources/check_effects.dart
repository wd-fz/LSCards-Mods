part of 'check_play.dart';

// Replay the reported positions using legal actions from the client. The
// caller supplies a real combined rule book, not a stand-in for the mod.
void checkEffects(KPack mod, RuleBook rules) {
  final engine = GameEngine(rules);
  final mc = mod.id == 'mc';
  final faction = mc ? 'overworld' : 'foundation';
  final hq = rules[rules.primary(faction).hq];
  MatchState battle(
    List<String> hand, {
    List<String> allies = const [],
    List<String> enemies = const [],
    List<String> front = const [],
    int credits = 24,
    int capacity = 24,
  }) {
    final deck = List.filled(12, mc ? 'mc.c270' : 'scp.c013');
    var uid = 3;
    return MatchState(
      a: Commander(
        faction: faction,
        hand: hand,
        deck: deck,
        capacity: capacity,
        credits: credits,
      ),
      b: Commander(faction: faction, deck: deck, capacity: 10),
      pieces: [
        Piece.deploy(1, Side.a, hq, 0),
        Piece.deploy(2, Side.b, hq, 0),
        for (final (i, id) in allies.indexed)
          Piece.deploy(uid++, Side.a, rules[id], i + 1),
        for (final (i, id) in enemies.indexed)
          Piece.deploy(uid++, Side.b, rules[id], i + 1),
        for (final (i, id) in front.indexed)
          Piece.deploy(uid++, Side.b, rules[id], i).copyWith(lane: Lane.front),
      ],
      phase: Phase.battle,
      turn: 7,
      nextUid: uid,
      rng: 1939,
    );
  }

  Iterable<Play> plays(MatchState s, String id) => engine
      .view(s, s.active)
      .legal
      .whereType<Play>()
      .where((p) => s.player(s.active).hand[p.index] == id);
  MatchState use(MatchState s, String id, {int? target}) {
    final actions = plays(s, id).where((p) => p.target == target);
    check(actions.isNotEmpty, 'Missing legal play $id on $target');
    return step(engine, s, actions.first);
  }

  MatchState round(MatchState s) =>
      step(engine, step(engine, s, const EndTurn()), const EndTurn());

  if (mc) {
    const hidden = 'mc.c283', zombie = 'mc.c270', expose = 'mc.c337';
    for (final allies in [
      [hidden],
      [hidden, zombie],
      [hidden, hidden],
      [zombie],
    ]) {
      final before = battle(
        [expose],
        allies: allies,
        enemies: [hidden, zombie],
      );
      final after = use(before, expose);
      var revealed = 0;
      for (final u in before.pieces.where((u) => u.uid > 2)) {
        final v = after.piece(u.uid)!;
        if (u.owner == Side.a && u.has(Trait.covert) && !v.has(Trait.covert)) {
          revealed++;
          check(
            v.attack == u.attack + 2 && v.health == u.health + 3,
            'Wrong exposure buff',
          );
        } else if (u.owner == Side.b && !u.has(Trait.covert)) {
          check(v.pinned, 'Exposure missed the visible enemy');
        } else {
          check(
            canonicalJson(u.toJson()) == canonicalJson(v.toJson()),
            'Exposure changed a bystander or a concealed enemy',
          );
        }
      }
      check(
        revealed == (allies.contains(hidden) ? 1 : 0),
        'Wrong exposure count',
      );
    }
    const gazz = 'mc.c297', breath = 'mc.c317';
    // End the dragon's turn to receive a real copy of dragon breath.
    final ready = round(battle([], allies: ['mc.c292'], enemies: [gazz]));
    final hit = use(ready, breath, target: 2);
    check(
      hit.piece(2)!.health == 20 && hit.piece(4)!.health == 13,
      'Transferred damage must give Gazz +5 once',
    );
    // The hidden caster hits the unit, then HQ, for 2 each. Both hits count.
    final wave = round(battle([], allies: ['mc.c302'], enemies: [gazz]));
    check(
      wave.piece(2)!.health == 20 && wave.piece(4)!.health == 16,
      'Gazz missed area damage or counted a hit twice',
    );
    final wounded = ready.copyWith(
      pieces: [
        for (final p in ready.pieces)
          if (p.uid == 4) p.copyWith(health: 2) else p,
      ],
    );
    check(
      use(wounded, breath, target: 2).piece(4) == null,
      'Lethal damage cannot revive Gazz',
    );

    const beacon = 'mc.c269', apple = 'mc.c324';
    final deployed = use(battle([beacon, apple, apple]), beacon);
    final first = use(deployed, apple);
    final later = round(first);
    final expired = round(deployed);
    check(
      deployed.a.credits - first.a.credits == 2 &&
          first.a.credits - use(first, apple).a.credits == 3 &&
          later.a.credits - use(later, apple).a.credits == 3 &&
          expired.a.credits - use(expired, apple).a.credits == 3,
      'Beacon must discount only the next order this turn',
    );
    return;
  }

  // Preserve the exact opening that once allowed a 2K win on turn two.
  final decks = presets(mod, strict: true);
  Loadout starter(String title) =>
      decks.singleWhere((d) => d.name == title).loadout;
  var opening = engine.start(starter('异常档案'), starter('齿轮复苏'), seed: 1);
  for (final action in [
    Mulligan(),
    Mulligan(),
    const EndTurn(),
    const CallReserve(),
  ]) {
    opening = step(engine, opening, action);
  }
  const faith = 'scp.c110';
  final options = plays(opening, faith).toList();
  check(
    opening.turn == 2 && opening.b.credits == 2 && options.length == 2,
    'Unexpected Faith opening',
  );
  final costs = {'scp.c163': 5, 'scp.c218': 10};
  for (final play in options) {
    final after = step(engine, opening, play);
    final card = after.b.hand.last;
    check(
      play.option != null &&
          costs.remove(card) == rules[card].cost &&
          after.b.hand.length == opening.b.hand.length &&
          after.b.deck.length == opening.b.deck.length &&
          after.b.credits == 0 &&
          plays(after, card).isEmpty &&
          !after.b.hand.contains('scp.c095') &&
          after.winner == null &&
          after.piece(1)!.health == 20 &&
          after.piece(2)!.health == 20,
      'Faith must add one full-price development without ending the game',
    );
  }
  check(costs.isEmpty, 'Missing Faith development');

  const soldier = 'scp.c012', guard = 'scp.c015', foil = 'scp.c184';
  for (final center in [guard, 'scp.c010']) {
    final flat = use(
      battle(
        [foil, 'scp.c091'],
        allies: [soldier],
        enemies: [soldier, center, soldier],
        front: [soldier],
      ),
      foil,
    );
    final troops = flat.pieces.where((p) => p.uid > 2);
    check(
      troops.length == 5 &&
          troops.every(
            (u) => u.health == 1 && u.attack == 1 && u.traits.isEmpty,
          ),
      'Foil did not clear the original abilities and stats',
    );
    final after = use(flat, 'scp.c091', target: 5);
    check(
      after.pieces.length == 4 &&
          after.piece(3) != null &&
          after.piece(7)?.lane == Lane.front &&
          after.piece(2)!.health == 20,
      'Foil hit another line, missed a neighbour or fired the old death effect',
    );
  }

  const virus = 'scp.c192', contain = 'scp.c210', fox = 'scp.c019';
  // The second subject has both a death effect and suppression immunity.
  for (final subject in [soldier, 'scp.c053']) {
    for (final target in [3, 4]) {
      final before = battle(
        [fox, virus],
        allies: [subject],
        enemies: [subject, subject, guard],
        front: [subject],
      );
      final wiped = use(before, virus, target: target);
      check(
        wiped.a.hand.length == 2 &&
            wiped.a.hand.last == subject &&
            wiped.pieces.length == 3 &&
            wiped.piece(6)?.cardId == guard,
        'Virus missed a match or duplicated the reward',
      );
      if (subject != soldier) {
        check(
          wiped.a.deck.length == before.a.deck.length + 1 &&
              wiped.b.deck.length == before.b.deck.length + 3,
          'Virus lost death effects',
        );
      }
      final armed = use(before, fox);
      final after = use(armed, contain, target: target);
      final copy =
          rules[after.a.deck.singleWhere(
            (c) => RuleBook.printId(c) == subject,
          )];
      check(
        after.pieces.length == 4 &&
            after.piece(6)?.cardId == guard &&
            after.piece(8)?.cardId == fox &&
            after.a.hand.single == virus &&
            after.a.deck.length == armed.a.deck.length + 1 &&
            after.b.deck.length == armed.b.deck.length &&
            after.a.count('casualties') == 0 &&
            after.b.count('casualties') == 0 &&
            copy.attack == rules[subject].attack + 1 &&
            copy.health == rules[subject].health + 1,
        'Containment must erase both sides without death and shuffle one +1/+1 copy',
      );
    }
  }
  const memory = 'scp.c087';
  for (final main in ['tide', 'foundation']) {
    final deck = Deck('测试', main, [
      ...Deck.starter(rules, main, '起始').cards.take(38),
      memory,
    ], ally: main == 'tide' ? 'foundation' : null);
    final issues = deck.inspect(rules);
    check(
      main == 'tide' ? issues.contains(DeckIssue.allyElite) : issues.isEmpty,
      'Bad Memory deck eligibility for $main',
    );
  }
  final saved = round(battle([memory, memory], credits: 5, capacity: 10));
  final restored = use(saved, memory);
  check(
    saved.a.credits == 11 &&
        restored.a.credits == 16 &&
        use(restored, memory).a.credits == 16,
    'Memory must pay the surplus once',
  );
}
