part of 'check_play.dart';

// Execute both legal choices, including a second decision with the actual
// card returned by the first one. No product may leak into a starting deck.
void checkProjects(KPack mod, RuleBook rules) {
  final mc = mod.id == 'mc';
  final entries = mod.rules.cards.values.where(
    (c) => c.id.split('.').length == 3,
  );
  final products = entries.where((c) => c.token).map((c) => c.id).toSet();
  final roots = entries.where((c) => c.collectible && c.options.isNotEmpty);
  final seen = <String>{};
  final engine = GameEngine(rules);

  void choose(CardDef card, MatchState state) {
    final plays = engine
        .view(state, Side.a)
        .legal
        .whereType<Play>()
        .where((p) => p.index == 0)
        .toList();
    check(
      card.options.length == 2 &&
          plays.length == 2 &&
          plays.map((p) => p.option).toSet().containsAll(card.options.keys),
      'Missing manual choice for ${card.id}',
    );
    for (final play in plays) {
      final branch = card.options[play.option]!;
      final id = branch.effects.single.token!;
      final result = step(engine, state, play);
      check(
        result.a.hand.single == id &&
            mod.name(id) == branch.skill &&
            id.startsWith(card.id.substring(0, card.id.lastIndexOf('.') + 1)) &&
            products.contains(id) &&
            seen.add(id) &&
            rules[id].copyLimit == 0,
        'Wrong, shared or collectible output for ${card.id}',
      );
      if (rules[id].options.isNotEmpty) choose(rules[id], result);
    }
  }

  for (final c in roots) {
    final s = table(rules, c);
    choose(c, s.copyWith(a: s.a.copyWith(hand: [c.id])));
  }
  check(
    roots.length == (mc ? 12 : 8) &&
        products.length == (mc ? 30 : 22) &&
        seen.containsAll(products),
    'Orphaned development product in ${mod.id}',
  );
  final counters = entries.where((c) => c.kind == CardKind.counter);
  check(counters.length == (mc ? 36 : 32), 'Missing counters');
  for (final c in counters) {
    final script = c.script;
    final troop = rules[mc ? 'mc.c270' : 'scp.c012'];
    final advance = script.startsWith('on enemyMarch');
    final growth = script.startsWith('on enemyGrowth');
    final order = script.contains('playedKind=="order"');
    final deploy = script.contains('playedKind!="order"');
    final hand = growth
        ? 'scp.c114'
        : order
        ? (mc ? 'mc.c324' : 'scp.c090')
        : troop.id;
    final setup = table(rules, c);
    final state = setup.copyWith(
      a: setup.a.copyWith(hand: [hand], credits: 10, capacity: 10),
      b: setup.b.copyWith(secrets: [c.id], capacity: 10, credits: 10),
      pieces: [
        setup.piece(1)!,
        setup.piece(2)!,
        Piece.deploy(
          3,
          Side.a,
          troop,
          1,
          fresh: false,
        ).copyWith(lane: advance ? Lane.support : Lane.front, attack: 5),
        Piece.deploy(4, Side.b, troop, 1, fresh: false),
      ],
    );
    final action = advance
        ? const Advance(3, 0)
        : deploy
        ? engine.view(state, Side.a).legal.whereType<Play>().first
        : order || growth
        ? const Play(0)
        : Attack(3, script.contains('!target.hq') ? 4 : 2);
    final result = engine.apply(state, Side.a, action);
    check(
      result.accepted &&
          result.state.b.secrets.isEmpty &&
          result.events
                  .where((e) => e.type == EventType.reveal && e.cardId == c.id)
                  .length ==
              1,
      'Counter did not trigger: ${c.id} ${result.events.map((e) => e.code).join(',')}',
    );
  }
  stdout.writeln([
    mod.id,
    roots.length,
    'research trees',
    seen.length,
    'products',
    counters.length,
    'counters',
  ]);
}
