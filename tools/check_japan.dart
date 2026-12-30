// Exercise 1.1.0 through the same parser, legal-move generator, engine,
// serialization and combined libraries that a player gets. No mock effects.
import 'dart:io';

import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';
import 'package:lscards/pack/official_catalog.dart';

import 'build_japan.dart' show prior, release, require;
import 'matchups.dart' show readExtra;

const a = Side.a, b = Side.b;

void main(List<String> args) {
  final stock = KPack.decode(
    File(args.elementAtOrNull(0) ?? '.validator/assets/harbor.kpack')
        .readAsBytesSync(),
  );
  final payload = File(args.elementAtOrNull(1) ?? release).readAsBytesSync();
  final mod = KPack.decode(payload);
  final old = KPack.decode(File(prior).readAsBytesSync());
  final pack = stock.withMod(mod.restoreStockAssets(stock));
  final previous = stock.withMod(old.restoreStockAssets(stock));
  require(
    previous.networkRulesHash != pack.networkRulesHash,
    'Old and new peers must reject each other',
  );
  final rules = pack.rules;
  int lessons(KPack k) =>
      (readJson(k.files['assets/training.json']!) as List).length;
  require(
    mod.rules.cards.length == 289 &&
        old.rules.cards.keys.every(mod.rules.cards.containsKey) &&
        pack.restoredCatalog == null &&
        previous.restoredCatalog != null &&
        lessons(pack) == lessons(stock) &&
        lessons(previous) == lessons(stock) + 3,
    'Unexpected card count, removed ID or historical lesson override',
  );
  final used = <String>{};
  for (final c in mod.rules.cards.values) {
    if (c.faction == 'china' || c.kind == CardKind.headquarters) {
      require(
        canonicalJson(c.toJson()) == canonicalJson(old.rules[c.id].toJson()) &&
            old.name(c.id) == mod.name(c.id) &&
            old.description(c.id) == mod.description(c.id) &&
            canonicalJson(old.style(c.id).toJson()) ==
                canonicalJson(mod.style(c.id).toJson()),
        'Unexpected edit: ${c.id}',
      );
    }
    if (c.faction != 'japan') continue;
    final style = pack.style(c.id);
    require(
      used.add('${style.art}:${style.index}') &&
          pack.artwork(c.id) != null &&
          pack.name(c.id).trim().isNotEmpty,
      'Missing or reused art: ${c.id}',
    );
    require(c.dependencies.every(rules.cards.containsKey), 'Bad link: ${c.id}');
    if (c.token) {
      require(
        mod.rules.cards.values.any(
          (source) =>
              source.faction == 'japan' &&
              source.collectible &&
              source.dependencies.contains(c.id),
        ),
        'Unreachable: ${c.id}',
      );
    }
  }
  final current = presets(pack, strict: true);
  require(
    current.where((d) => d.faction == 'japan').length == 4,
    'Missing Japanese preset',
  );
  for (final d in presets(previous, strict: true)) {
    final decoded = Deck.fromCode(d.code, rules);
    require(decoded.code == d.code, 'Failed to import ${d.name}');
    if (d.faction == 'china') {
      require(current.any((p) => p.code == d.code), 'Changed ${d.name}');
    }
  }
  final legacy = readExtra('tests/fixtures/japan/legacy.json', rules);
  final originals = presets(
    previous,
    strict: true,
  ).where((d) => d.faction == 'japan').toList();
  require(legacy.length == originals.length, 'Missing legacy deck');
  for (var i = 0; i < legacy.length; ++i) {
    require(
      legacy[i].copyWith(name: originals[i].name).code == originals[i].code,
      'Different pre-update deck: ${originals[i].name}',
    );
  }
  for (final group in ['challenge', 'duel']) {
    for (final d in readExtra('tests/fixtures/japan/$group.json', rules)) {
      final code = File('docs/balance/1.1.0/${d.name}.txt')
          .readAsStringSync()
          .trim();
      require(
        Deck.fromCode(code, rules).code == d.code,
        'Share code does not match trial deck: ${d.name}',
      );
    }
  }
  final cn = current.firstWhere((d) => d.faction == 'china');
  final jp = mod.rules.cards.values
      .where((c) => c.collectible && c.faction == 'japan')
      .toList();
  for (final card in jp) {
    final deck = Deck('盟国', 'china', [
      ...cn.cards.skip(1),
      card.id,
    ], ally: 'japan');
    final issues = deck.inspect(rules);
    require(
      card.rarity == Rarity.elite
          ? issues.length == 1 && issues.contains(DeckIssue.allyElite)
          : issues.isEmpty,
      'Wrong ally eligibility: ${card.id}',
    );
  }

  final game = GameEngine(rules);
  String id(String key) => key.contains('.') ? key : 'japan.$key';
  Piece piece(
    String name,
    int uid, {
    Side side = a,
    int slot = 1,
    bool front = false,
  }) => Piece.deploy(
    uid,
    side,
    rules[id(name)],
    slot,
    fresh: false,
  ).copyWith(lane: front ? Lane.front : Lane.support);
  MatchState battle(
    List<String> hand, {
    List<Piece> field = const [],
    List<String> enemy = const ['map', 'smoke', 'ammo'],
    List<String> secrets = const [],
    List<String> deck = const [
      'ki27',
      'haGo',
      'gun92',
      'watch',
      'torpedo',
      'rifle38',
      'coast',
    ],
    int credits = 24,
    int capacity = 10,
  }) => MatchState(
    a: Commander(
      faction: 'japan',
      formation: const ['japan'],
      credits: credits,
      capacity: capacity,
      hand: hand.map(id).toList(),
      deck: deck.map(id).toList(),
    ),
    b: Commander(
      faction: 'japan',
      formation: const ['japan'],
      credits: 10,
      capacity: 10,
      secrets: secrets.map(id).toList(),
      hand: enemy.map(id).toList(),
      deck: ['japan.coast', 'japan.haGo', 'japan.tender'],
    ),
    phase: Phase.battle,
    turn: 9,
    rng: 12213,
    nextUid: 20,
    pieces: [
      piece('hq', 1, slot: 0),
      piece('hq', 2, slot: 0, side: b),
      ...field,
    ],
  );
  var actions = 0;
  Transition step(MatchState s, GameAction move) {
    final result = game.apply(s, s.active, move);
    final context = '${s.player(s.active).hand} ${move.toJson()}';
    require(result.accepted, '$context: ${result.events.lastOrNull?.code}');
    MatchState decode(MatchState x) =>
        MatchState.fromJson(asJson(readJson(jsonBytes(x.toJson()))));
    final replay = game.apply(
      decode(s),
      s.active,
      GameAction.fromJson(move.toJson()),
    );
    require(
      replay.accepted &&
          replay.state.hash == result.state.hash &&
          result.state.hash == decode(result.state).hash &&
          canonicalJson(result.events.map((e) => e.toJson()).toList()) ==
              canonicalJson(replay.events.map((e) => e.toJson()).toList()),
      'Replay mismatch: $context',
    );
    actions++;
    return result;
  }

  MatchState move(MatchState s, GameAction act) => step(s, act).state;
  List<Play> plays(MatchState s) =>
      game.view(s, s.active).legal.whereType<Play>().toList();
  MatchState play(MatchState s, {int? target, String? option}) {
    final choices = plays(s).where(
      (p) =>
          p.index == 0 &&
          (target == null || p.target == target) &&
          (option == null || p.option == option),
    );
    require(choices.isNotEmpty, 'Missing play: ${s.a.hand}, $target $option');
    return move(s, choices.first);
  }

  // A friendly unit of each relevant type, and both weak and sturdy enemies.
  final field = [
    piece('chiHa', 3),
    piece('hien', 4, slot: 2),
    piece('rifle38', 5, slot: 3),
    piece('haGo', 6, side: b),
    piece('ki21', 7, side: b, slot: 2),
    piece('zero', 8, side: b, slot: 3),
    piece('chiNu', 9, side: b, slot: 4),
    piece('coast', 10, side: b, slot: 0, front: true),
  ];
  for (final card in jp) {
    final s = battle([card.id], field: field);
    final choices = plays(s);
    require(choices.isNotEmpty, 'No legal move: ${card.id}');
    require(
      !game
          .apply(
            s.copyWith(a: s.a.copyWith(credits: card.cost - 1)),
            a,
            choices.first,
          )
          .accepted,
      'Unaffordable: ${card.id}',
    );
    final options = <String?>{};
    for (final act in choices) {
      if (!options.add(act.option)) continue;
      final result = step(s, act);
      if (card.kind == CardKind.counter) {
        require(
          result.state.a.secrets.single == card.id &&
              !result.events.any((e) => e.cardId == card.id),
          'Public counter: ${card.id}',
        );
      }
    }
    require(
      options.containsAll(card.options.keys),
      'Incomplete options: ${card.id}',
    );
    if (card.options.isNotEmpty) {
      require(
        !game.apply(s, a, const Play(0)).accepted &&
            !game.apply(s, a, const Play(0, option: 'plan.99')).accepted,
        'Missing/invalid choice accepted: ${card.id}',
      );
    }
    if (card.kind.isUnit && card.maneuver == null) {
      final empty = battle([card.id]);
      require(plays(empty).isNotEmpty, 'No empty-board deployment: ${card.id}');
      play(empty);
    }
  }

  // Run every concealed response through the real opponent action that can
  // reveal it. Do not assume that just passing the schema makes it usable.
  final reactions = <String, (List<String>, List<Piece>, GameAction)>{
    for (final counter in ['lights', 'concealed', 'flare', 'boom'])
      counter: ([], [piece('gun92', 3)], const Attack(3, 2)),
    'ambush': ([], [piece('haGo', 3, front: true)], const Attack(3, 2)),
    'intercept': ([], [piece('dive', 3)], const Attack(3, 2)),
    'battery': ([], [piece('gun90', 3)], const Attack(3, 2)),
    for (final counter in ['radio', 'dummy'])
      counter: (['map'], [], const Play(0)),
    'watch': (['coast'], [], const Play(0, slot: 0)),
    'radar': (['falcon'], [], const Play(0, slot: 0)),
    'scramble': (['dive'], [], const Play(0, slot: 0)),
    'ditch': ([], [piece('haGo', 3)], const Advance(3, 0)),
    'trail': ([], [piece('rail', 3)], const Advance(3, 0)),
    'reverse': ([], [piece('rail', 3)], const Advance(3, 0)),
    'interdict': (['motor'], [], const Play(0)),
  };
  require(
    reactions.length == jp.where((c) => c.kind == CardKind.counter).length,
    'Missing reaction scenarios',
  );
  for (final e in reactions.entries) {
    final (hand, units, action) = e.value;
    final t = step(battle(hand, field: units, secrets: [e.key]), action);
    require(
      t.state.b.secrets.isEmpty &&
          t.events
                  .where(
                    (v) => v.type == EventType.reveal && v.cardId == id(e.key),
                  )
                  .length ==
              1,
      'Never triggered: ${e.key}',
    );
    if (e.key == 'boom') {
      require(
        t.state.piece(1)!.health == 18 && t.state.piece(2)!.health == 20,
        'Wrong damage recipient',
      );
    }
    if (e.key == 'interdict') {
      require(
        t.state.a.capacity == 10 && t.state.b.hand.length == 4,
        'Slot denial or reward missing',
      );
    }
    if (e.key == 'scramble') {
      require(
        t.state.pieces.last.cardId == 'japan.cover' &&
            !t.state.pieces.any((u) => u.cardId == 'japan.dive'),
        'Interception failed',
      );
    }
  }
  final safe = move(battle(['map'], secrets: ['watch']), const Play(0));
  require(safe.b.secrets.single == id('watch'), 'Non-matching trigger fired');
  final choice = battle(['tokyo'], credits: 5, capacity: 5);
  require(play(choice, option: 'plan.0').a.credits == 7, 'Slot overflow lost');
  require(
    play(choice, option: 'plan.1').a.hand.join(',') ==
        'japan.garrison,japan.ammo',
    'Transport choice failed',
  );
  final delayed = play(battle(['drums'], capacity: 5, credits: 5));
  final next = move(move(delayed, const EndTurn()), const EndTurn());
  require(next.a.credits == next.a.capacity + 2, 'Next turn supply failed');
  final after = move(move(next, const EndTurn()), const EndTurn());
  require(after.a.credits == after.a.capacity, 'Floating barrels repeated');
  final convoy = play(battle(['nankai'], field: [piece('alpine', 3)]));
  require(
    convoy.piece(20)!.attack == rules['japan.nankai'].attack + 1 &&
        convoy.piece(21)!.cardId == 'japan.bearers' &&
        convoy.piece(21)!.attack == 3,
    'Mountain entry order broken',
  );
  final full = play(
    battle(
      ['dawnDeck'],
      field: [for (var i = 0; i < 4; i++) piece('coast', 3 + i, slot: i + 1)],
    ),
  );
  require(
    full.piece(20) == null && full.a.hand.length == 1,
    'Full support line must skip summons, not draw',
  );
  final gun = play(
    battle(
      ['turret'],
      credits: 6,
      field: [
        piece('chiHa', 3),
        piece('haGo', 4, side: b),
      ],
    ),
    target: 3,
  );
  require(
    gun.a.credits == 4 &&
        gun.piece(3)!.cardId == 'japan.shinhoto' &&
        gun.piece(4)!.health == rules['japan.haGo'].health &&
        gun.a.hand.length == 1,
    'Conversion paid wrong cost or triggered deployment',
  );
  final fighter = play(
    battle(['radial'], field: [piece('hien', 3)]),
    target: 3,
  );
  require(
    fighter.piece(3)!.cardId == 'japan.ki100' && fighter.a.hand.length == 2,
    'Engine conversion failed',
  );
  final air = play(battle(['airfield', 'ki21', 'dive']));
  final wave = play(play(air));
  require(
    wave.piece(21)!.health == rules['japan.ki21'].health + 1 &&
        wave.piece(22)!.health == rules['japan.dive'].health,
    'Airfield limit',
  );
  final volley = play(
    battle(
      ['savo'],
      field: [
        for (var i = 0; i < 3; i++)
          piece('tunnel', 3 + i, side: b, slot: i + 1),
      ],
    ),
  );
  require(
    volley.pieces.where((u) => u.suppressed && u.health == 1).length == 2,
    'Both hits must use the same two selected units',
  );
  final moon = play(
    battle(
      ['moon'],
      field: [
        for (var i = 0; i < 4; i++)
          piece('tunnel', 3 + i, side: b, slot: i + 1),
      ],
    ),
    target: 4,
  );
  require(
    moon.piece(4)!.pinned &&
        !moon.piece(6)!.suppressed &&
        moon.pieces.where((u) => u.suppressed).length == 3,
    'Adjacency lost',
  );
  final dawn = step(
    battle(
      ['dawn'],
      field: [
        piece('china.militia', 3, side: b),
        piece('scope97', 4, side: b, slot: 2),
        piece('chiNu', 5, side: b, slot: 3),
      ],
    ),
    const Play(0),
  );
  require(
    dawn.state.piece(3) == null &&
        dawn.events.any((e) => e.type == EventType.suppress && e.target == 3) &&
        dawn.state.piece(4)!.has(Trait.covert) &&
        !dawn.state.piece(5)!.suppressed &&
        dawn.state.piece(5)!.health == 4,
    'Dawn ignored suppression threshold, armor or covert',
  );
  final azure = play(
    battle(
      ['china.azure', 'china.yamamoto'],
      enemy: ['china.yamamoto', 'map'],
      field: [
        piece('hien', 3),
        piece('ki67', 4, side: b),
        piece('coast', 5, side: b, slot: 2),
      ],
    ),
  );
  require(
    azure.a.hand.isEmpty &&
        azure.b.hand.single == 'japan.map' &&
        azure.piece(3) == null &&
        azure.piece(4) == null &&
        azure.piece(5) != null,
    'Legacy air counter lost',
  );
  require(
    play(battle(['china.war'])).piece(2)!.health == 8,
    'Legacy Tokyo rule lost',
  );
  stdout.writeln(
    '${jp.length} Japanese cards, ${reactions.length} counters, '
    '$actions action/serialization checks passed. Network ${pack.networkRulesHash}',
  );
}
