part of 'check_play.dart';

// Probe keyword effects on board, independently of card text and deck AI.
void checkKeywords(KPack mod, RuleBook rules) {
  final engine = GameEngine(rules);
  final mc = mod.id == 'mc';
  final soldier = rules[mc ? 'mc.c270' : 'scp.c012'];
  final order = mc ? 'mc.c324' : 'scp.c090';
  final enemy = Piece.deploy(4, Side.b, soldier, 1, fresh: false);
  MatchState board(
    String key, {
    List<String>? hand,
    bool front = false,
    Piece? defender,
    CardDef? neighbor,
  }) {
    final card = rules['${mod.id}.$key'];
    final s = table(rules, card);
    return s.copyWith(
      a: s.a.copyWith(hand: hand ?? [order], credits: 10, capacity: 10),
      b: s.b.copyWith(credits: 10, capacity: 10, hand: List.filled(4, order)),
      pieces: [
        s.piece(1)!,
        s.piece(2)!,
        Piece.deploy(
          3,
          Side.a,
          card,
          1,
          fresh: false,
        ).copyWith(lane: front ? Lane.front : Lane.support),
        defender ?? enemy,
        if (neighbor != null)
          Piece.deploy(5, Side.a, neighbor, 2, fresh: false),
      ],
      nextUid: 6,
    );
  }

  MatchState play(MatchState s) => step(
    engine,
    s,
    engine
        .view(s, s.active)
        .legal
        .whereType<Play>()
        .firstWhere((p) => p.index == 0),
  );
  MatchState deploy(String key) {
    final s = board(key);
    return play(
      s.copyWith(
        a: s.a.copyWith(hand: [s.piece(3)!.cardId, order]),
        pieces: s.pieces.where((u) => u.uid != 3),
      ),
    );
  }

  MatchState hit(String key, {int health = 1, bool pinned = false}) => step(
    engine,
    board(
      key,
      front: true,
      defender: enemy.copyWith(
        attack: 0,
        health: health,
        pinnedUntil: pinned ? 9 : 0,
      ),
    ),
    const Attack(3, 4),
  );
  if (mc) {
    final first = play(board('pulse.01', hand: [order, order]));
    check(
      first.piece(4)!.health == 3 && play(first).piece(4)!.health == 1,
      '脉冲',
    );
    final bell = play(board('bell.03', hand: [soldier.id]));
    check(bell.piece(1)!.health == 21, '集市');
    final dig = step(
      engine,
      board('dig.01', front: true, defender: enemy.copyWith(attack: 6)),
      const Attack(3, 4),
    );
    check(dig.piece(3) == null && dig.a.hand.length == 2, '发掘');
    final reef = board('reef.01', neighbor: soldier);
    final wounded = reef.copyWith(
      pieces: [
        for (final u in reef.pieces)
          if (u.uid == 5) u.copyWith(health: 2) else u,
      ],
    );
    check(step(engine, wounded, const EndTurn()).piece(5)!.health == 3, '潮涌');
    final trade = deploy('gold.01');
    check(trade.a.hand.length == 2 && trade.a.discard.contains(order), '易货');
    final rift = hit('rift.02');
    check(rift.piece(3) == null && rift.a.hand.last == 'mc.rift.02', '折跃');
    final echo = board('echo.01');
    check(
      play(echo.copyWith(active: Side.b)).piece(3)!.attack ==
          echo.piece(3)!.attack + 2,
      '回响',
    );
    final vault = hit('vault.01');
    check(
      vault.a.hand.length == 2 &&
          vault.piece(3)!.attack == 3 &&
          vault.piece(3)!.health == 3,
      '试炼',
    );
    final brew = board('brew.01');
    check(play(brew).piece(3)!.health == brew.piece(3)!.health + 1, '酿造');
    final frost = hit('frost.01', health: 3, pinned: true);
    check(frost.piece(3)!.attack == 3 && frost.piece(3)!.health == 5, '追寒');
    final rail = step(engine, board('rail.04'), const Advance(3, 0));
    check(rail.a.credits == 12, '到站');
    final before = board('rune.01', hand: [soldier.id]);
    final rune = step(
      engine,
      before,
      engine.view(before, Side.a).legal.whereType<Play>().last,
    );
    check(rune.piece(6)!.attack == 3 && rune.piece(6)!.health == 4, '传习');
  } else {
    final clock = board('clock.01', hand: [order, order]);
    final once = play(play(clock)).piece(3)!;
    check(
      once.attack == clock.piece(3)!.attack + 1 &&
          once.health == clock.piece(3)!.health + 1,
      '精加工',
    );
    final mandate = board('mandate.01');
    check(
      step(engine, mandate, const EndTurn()).piece(3)!.attack ==
          mandate.piece(3)!.attack + 2,
      '审议',
    );
    final spear = board('spear.02', neighbor: soldier);
    final line = step(engine, spear, const Advance(5, 0));
    check(
      line.piece(3)!.attack == spear.piece(3)!.attack + 1 &&
          line.piece(5)!.health == soldier.health + 1,
      '接应',
    );
    check(deploy('lock.02').piece(4)!.pinned, '封控');
    final archive = board('archive.01', hand: List.filled(3, order));
    final two = play(play(archive));
    check(two.a.hand.length == 5 && play(two).a.hand.length == 8, '归档');
    final cell = step(engine, board('cell.01'), const Advance(3, 0));
    check(cell.b.hand.length == 3, '潜入');
    final brass = board(
      'brass.02',
      hand: ['scp.brass.24'],
      neighbor: rules['scp.brass.01'],
    );
    check(
      step(engine, brass, const Play(0, target: 5)).piece(3)!.attack ==
          brass.piece(3)!.attack + 1,
      '啮合',
    );
    final physics = deploy('physics.01');
    check(
      physics.piece(4)!.health == 1 && physics.b.revealed.length == 1,
      '评估组',
    );
  }
}
