import 'dart:io';

import '../build_packs.dart' show checkPrintedKeywords;
import '../check_play.dart' show runStarters;

import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/pack/kpack.dart';

import 'build.dart';

void main(List<String> args) {
  final probe = args.contains('--probe');
  final stock = readPack('${args.first}/assets/harbor.kpack');
  final packs = [
    for (final key in keys) readPack('$out/$key${probe ? ".probe" : ""}.kpack'),
  ];
  final full = stock.withMods(packs);
  final rules = full.rules;
  final allPresets = presets(full, strict: true);
  stdout.writeln(
    '${rules.cards.length} cards, ${rules.factions.length} factions, ${rules.definitions.length} keywords, ${allPresets.length} presets',
  );
  require(
    allPresets.length ==
        [
          stock,
          ...packs,
        ].fold<int>(0, (n, p) => n + presets(p, strict: true).length),
    'Lost presets',
  );
  require(
    rules.cards.length ==
        [stock, ...packs].fold<int>(0, (n, p) => n + p.rules.cards.length),
    'Lost cards',
  );
  require(
    full.networkRulesHash == stock.withMods(packs.reversed).networkRulesHash,
    'Order-dependent rules',
  );
  for (final deck in allPresets) {
    Deck.fromCode(deck.code, rules).validate(rules);
  }
  for (final (index, mod) in packs.indexed) {
    final key = keys[index];
    final p = data(key);
    final old = p['base'] as String;
    if (old.isNotEmpty) {
      final previous = readPack(old);
      for (final deck in presets(previous, strict: true)) {
        Deck.fromCode(deck.code, rules).validate(rules);
      }
      for (final c in previous.rules.cards.values) {
        require(mod.rules[c.id].collectible == c.collectible, 'Lost ${c.id}');
      }
    }
    for (final c in mod.rules.cards.values) {
      require(full.name(c.id) == mod.name(c.id), 'Wrong title ${c.id}');
      require(probe || full.artwork(c.id) != null, 'No art ${c.id}');
    }
    for (final entry in mod.appearances.entries) {
      require(
        entry.value.art.isEmpty || mod.artwork(entry.key) != null,
        'Missing appearance for ${entry.key} in $key',
      );
    }
    final newCards = (p['cards'] as List)
        .map((item) => rules[asJson(asJson(item)['rule'])['id'] as String])
        .toList();
    require(
      newCards.where((c) => c.collectible).length == p['added'],
      'Wrong size $key',
    );
    if (key == "scp") verifyNames(mod);
    verifyReferences(mod);
    checkPrintedKeywords(mod);
    for (final c in newCards.where((c) => c.resistance > 0)) {
      require(
        full
            .description(c.id)
            .replaceAll(' ', '')
            .contains('抵抗${c.resistance}'),
        'Missing resistance count for ${c.id}',
      );
    }
    exercise(full, newCards);
    if (args.contains("--play")) runStarters(mod, full);
    stdout.writeln(
      '$key: ${mod.rules.cards.values.where((c) => c.collectible).length} collectible, ${p["added"]} new',
    );
  }
}

void verifyNames(KPack pack) {
  final anomaly = RegExp(r'^SCP-\d+(?:-\d+)?$');
  final squad = RegExp(r'^MTF [A-Za-z一-龥]+-\d+ \S+$');
  final ids = <String>{};
  var projects = 0, teams = 0;
  for (final c in pack.rules.cards.values.where((c) => c.kind.isUnit)) {
    final label = pack.name(c.id);
    if (c.keywords.containsKey('mtf') || label.startsWith('MTF ')) {
      require(
        squad.hasMatch(label) && ids.add(label.split(' ')[1]),
        'Invalid or repeated MTF $label',
      );
      teams++;
    } else if (c.keywords.containsKey('anomaly') || label.startsWith('SCP-')) {
      require(
        anomaly.hasMatch(label) && ids.add(label),
        'Invalid or repeated project $label',
      );
      projects++;
    }
  }
  require(teams >= 92 && projects >= 1500, 'Missing units');
  stdout.writeln('$projects numbered anomalies, $teams named teams');
}

/// Units, orders and generated cards may share a title. Any card whose rules
/// refer to one of them must say which one the player receives.
void verifyReferences(KPack pack) {
  final cards = pack.rules.cards.values;
  final labels = <String>{};
  var references = 0;
  for (final shared in sharedNames(cards, pack.name)) {
    final name = pack.name(shared.id);
    final label = cardReference(shared, name);
    require(labels.add(label), 'Indistinguishable cards: $label');
    for (final c in cards.where((c) => refersTo(c, shared.id))) {
      final text = pack.description(c.id);
      require(
        text.contains(label) &&
            !RegExp('${RegExp.escape(name)}(?![0-9（-])').hasMatch(text),
        'Ambiguous reference to ${shared.id} on ${c.id}: $text',
      );
      references++;
    }
  }
  if (pack.id == 'scp') {
    for (final id in ['scp.c093', 'scp.c094', 'scp.c168']) {
      require(
        pack.description(id).contains('SCP-166（4K 衍生步兵）'),
        'SCP-166 reference on $id',
      );
    }
    require(
      pack.name('scp.c027') == 'SCP-166' &&
          pack.lookup('alias.scp.c027') == 'SCP-166 腐质少女',
      'Lost the number or search alias of SCP-166',
    );
  }
  stdout.writeln('${pack.id}: $references references to shared titles');
}

void exercise(KPack pack, List<CardDef> cards) {
  final rules = pack.rules;
  final engine = GameEngine(rules);
  final troop = rules['scp.c012'];
  final draw = List.filled(30, troop.id);
  final seen = <String>{};
  var actions = 0, traps = 0, choices = 0;
  for (final c in cards) {
    final hq = rules[rules.primary(c.faction).hq];
    final flag = '${c.faction}_line';
    final marks = {if (rules.keywords.containsKey(flag)) 'kw:$flag': 1};
    final before = MatchState(
      a: Commander(
        faction: hq.faction,
        credits: 24,
        capacity: 24,
        hand: [c.id],
        deck: draw,
      ),
      b: Commander(
        faction: hq.faction,
        credits: 24,
        capacity: 24,
        hand: [troop.id],
        deck: draw,
      ),
      pieces: [
        Piece.deploy(1, Side.a, hq, 0),
        Piece.deploy(2, Side.b, hq, 0),
        Piece.deploy(
          3,
          Side.a,
          troop,
          1,
          fresh: false,
        ).copyWith(marks: marks, lane: Lane.front, attack: 5),
        Piece.deploy(4, Side.b, troop, 1, fresh: false),
      ],
      turn: 7,
      nextUid: 5,
      phase: Phase.battle,
      rng: 901,
    );
    final plays = engine
        .view(before, Side.a)
        .legal
        .whereType<Play>()
        .where((p) => p.index == 0);
    require(plays.isNotEmpty, 'No legal plays ${c.id}');
    if (c.options.isNotEmpty) {
      require(
        c.options.length == 2 && plays.length == 2,
        'Wrong option count ${c.id}',
      );
      choices++;
    }
    for (final play in plays) {
      final tx = engine.apply(before, Side.a, play);
      require(
        tx.accepted && !tx.events.any((e) => e.type == EventType.error),
        'Rejected ${c.id} $play',
      );
      actions++;
      if (c.options.isNotEmpty) {
        final branch = c.options[play.option]!;
        final id = branch.effects.single.token!;
        require(
          tx.state.a.hand.single == id &&
              pack.name(id) == branch.skill &&
              rules[id].copyLimit == 0 &&
              seen.add(id),
          'Wrong result for ${c.id}',
        );
      }
    }
    if (c.id == 'wwii.china.u013') {
      for (final opponent in ['japan', 'wwii_us']) {
        final start = before.copyWith(
          b: Commander(faction: opponent, deck: draw),
          pieces: [
            before.piece(1)!,
            Piece.deploy(2, Side.b, rules[rules.primary(opponent).hq], 0),
          ],
        );
        final move = engine.view(start, Side.a).legal.whereType<Play>().first;
        final tx = engine.apply(start, Side.a, move);
        require(
          tx.accepted &&
              tx.state.a.hand.length == (opponent == 'japan' ? 1 : 0) &&
              tx.state.piece(5)?.health == c.health - c.resistance + 1,
          'Resistance or matchup bonus, $opponent',
        );
      }
    }
    if (c.kind != CardKind.counter) continue;
    final advance = c.script.startsWith('on enemyMarch');
    final order = c.script.contains('playedKind=="order"');
    final deploy = c.script.contains('playedKind!="order"');
    final start = before.copyWith(
      a: before.a.copyWith(hand: [order ? 'scp.c090' : troop.id]),
      b: before.b.copyWith(secrets: [c.id]),
      pieces: [
        before.piece(1)!,
        before.piece(2)!,
        Piece.deploy(
          3,
          Side.a,
          troop,
          1,
          fresh: false,
        ).copyWith(lane: advance ? Lane.support : Lane.front, attack: 5),
        before.piece(4)!.copyWith(marks: marks),
      ],
    );
    final action = advance
        ? const Advance(3, 0)
        : deploy || order
        ? engine.view(start, Side.a).legal.whereType<Play>().first
        : Attack(3, c.script.contains('!target.hq') ? 4 : 2);
    final tx = engine.apply(start, Side.a, action);
    require(
      tx.accepted &&
          tx.state.b.secrets.isEmpty &&
          tx.events
                  .where((e) => e.type == EventType.reveal && e.cardId == c.id)
                  .length ==
              1,
      'Counter failed ${c.id}: ${tx.events.map((e) => e.code ?? e.type)}',
    );
    traps++;
  }
  require(
    seen.containsAll(cards.where((c) => !c.collectible).map((c) => c.id)),
    'Unreachable product',
  );
  stdout.writeln(
    '$actions plays, $traps counters triggered, $choices choices, ${seen.length} unique products',
  );
}
