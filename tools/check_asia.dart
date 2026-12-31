// Exercise the distributed overlay through the client, without simulating rules.
import 'dart:io';

import 'package:lscards/ai/opponent.dart';
import 'package:lscards/core/core.dart';
import 'package:lscards/deck/deck.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/network/envelope.dart';
import 'package:lscards/pack/kpack.dart';
import 'package:lscards/pack/official_catalog.dart';

import 'build_asia.dart' show archive, rows;
import 'build_japan.dart' show release;

const a = Side.a, b = Side.b;
KPack read(String path) => KPack.decode(File(path).readAsBytesSync());
void require(bool condition, String message) {
  if (!condition) throw StateError(message);
}

late KPack pack;
late GameEngine game;
RuleBook get rules => pack.rules;
MatchState table(
  List<String> hand, {
  String main = 'japan',
  String enemy = 'china',
  int credits = 12,
  List<String> friends = const [],
  List<String> foes = const [],
  List<String> otherHand = const ['china.northeast'],
  List<String> secrets = const [],
  List<String> deck = const [
    'japan.scout',
    'japan.bicycle',
    'japan.haGo',
    'japan.mg',
    'japan.rail',
  ],
  Set<int> front = const {},
  int hp = 20,
  int enemyHp = 20,
}) {
  final pieces = <Piece>[];
  var sa = 0, sb = 0, sf = 0;
  void put(int uid, Side who, String id) {
    final ahead = front.contains(uid);
    final position = ahead
        ? sf++
        : who == a
        ? sa++
        : sb++;
    pieces.add(
      Piece.deploy(
        uid,
        who,
        rules[id],
        position,
        fresh: false,
      ).copyWith(lane: ahead ? Lane.front : Lane.support),
    );
  }

  for (final (i, id) in friends.indexed) {
    put(i + 3, a, id);
  }
  for (final (i, id) in foes.indexed) {
    put(i + 3 + friends.length, b, id);
  }
  return MatchState(
    a: Commander(
      faction: main,
      capacity: 10,
      credits: credits,
      hand: hand,
      deck: deck,
    ),
    b: Commander(
      faction: enemy,
      capacity: 10,
      credits: 10,
      hand: otherHand,
      deck: const [
        'china.militia',
        'china.taiyuan',
        'china.xiangxi',
        'china.mountainGun',
      ],
      secrets: secrets,
    ),
    pieces: [
      Piece.deploy(
        1,
        a,
        rules[rules.primary(main).hq],
        sa,
      ).copyWith(health: hp),
      Piece.deploy(
        2,
        b,
        rules[rules.primary(enemy).hq],
        sb,
      ).copyWith(health: enemyHp),
      ...pieces,
    ],
    phase: Phase.battle,
    turn: 7,
    nextUid: 30,
    rng: 1942,
  );
}

List<Play> choices(MatchState s, String id) => game
    .view(s, s.active)
    .legal
    .whereType<Play>()
    .where((p) => s.player(s.active).hand[p.index] == id)
    .toList();
MatchState act(MatchState s, GameAction action) {
  final r = game.apply(s, s.active, action);
  final copy = MatchState.fromJson(asJson(readJson(jsonBytes(s.toJson()))));
  final move = GameAction.fromJson(
    asJson(readJson(jsonBytes(action.toJson()))),
  );
  final replay = game.apply(copy, copy.active, move);
  require(
    replay.accepted == r.accepted &&
        replay.state.hash == r.state.hash &&
        canonicalJson(replay.events.map((e) => e.toJson()).toList()) ==
            canonicalJson(r.events.map((e) => e.toJson()).toList()),
    'Replay differs for ${action.toJson()}',
  );
  require(
    r.accepted,
    'Rejected ${action.toJson()} ${r.events.map((e) => e.toJson())}',
  );
  return r.state;
}

MatchState play(MatchState s, String id, {int? at, int? slot}) {
  final legal = choices(s, id);
  final p = legal
      .where(
        (v) =>
            (at == null || v.target == at) && (slot == null || slot == v.slot),
      )
      .firstOrNull;
  require(
    p != null,
    'No playable $id at $at / $slot. ${legal.map((v) => v.toJson())}',
  );
  return act(s, p!);
}

void volunteer() {
  const id = 'china.volunteer';
  const pile = [
    'china.militia',
    'china.taiyuan',
    'china.xiangxi',
    'china.mountainGun',
  ];
  MatchState hand(int credits) =>
      table([id], main: 'china', enemy: 'japan', credits: credits, deck: pile);
  require(
    rules[id].cost == 5 && rules[id].rarity == Rarity.special,
    '自愿参军 must cost 5K',
  );
  for (final k in [2, 3, 4]) {
    final s = hand(k);
    final r = game.apply(s, a, const Play(0));
    require(
      choices(s, id).isEmpty && !r.accepted && r.state.hash == s.hash,
      '自愿参军 bypasses $k K or consumes the action',
    );
  }
  for (final k in [5, 8]) {
    final s = play(hand(k), id);
    require(
      s.a.credits == k - 5 &&
          s.piece(1)?.health == 26 &&
          s.a.hand.join() == pile.take(3).join() &&
          s.a.deck.length == 1,
      '自愿参军 changed the cost, draw order, draw count or +6 HQ at $k K',
    );
  }
  stdout.writeln('自愿参军: rejected at 2–4K; charged 5K, drew 3, HQ 20→26.');
}

void resistance() {
  const p = 'china.pk36', g = 'china.northeast', t = 'china.taiyuan';
  const other = 'japan.coast';
  const cut = 'japan.cutWire',
      smoke = 'japan.crossSmoke',
      fire = 'japan.crossfire',
      night = 'japan.nightScreen',
      raid = 'japan.railStrike';
  // A suppressed PK36 must not duplicate itself. An ordinary target loses only 2.
  final single = play(table([cut], foes: [p], credits: 1), cut, at: 3);
  require(
    single.b.hand.length == 1 &&
        single.piece(3) == null &&
        single.a.credits == 0,
    '切断联络: death trigger leaked',
  );
  require(
    play(table([cut], foes: [other]), cut, at: 3).piece(3)?.health == 1,
    '切断联络: ordinary unit',
  );
  final crowd = play(
    table([smoke], foes: [other, p, other, other]),
    smoke,
    at: 4,
  );
  require(
    crowd.piece(4) == null &&
        crowd.b.hand.contains(p) &&
        crowd.piece(3)!.pinned &&
        crowd.piece(5)!.pinned &&
        !crowd.piece(6)!.pinned &&
        crowd.a.hand.length == 1,
    '烟幕分割: adjacent pin, return and draw',
  );
  final lone = play(table([smoke], foes: [p, other]), smoke, at: 4);
  require(
    !lone.piece(3)!.pinned && lone.piece(4)!.pinned && lone.b.hand.length == 1,
    '烟幕分割: ordinary target',
  );
  // Count distinct units, not the resistance value of one print.
  final sparse = play(table([fire], foes: ['china.sunan', other]), fire);
  require(
    sparse.piece(3)?.health == 5 &&
        !sparse.piece(3)!.suppressed &&
        sparse.piece(4)?.health == 2,
    '交叉弹幕: one unit with two stacks',
  );
  final area = play(table([fire], foes: [g, t, other], friends: [p]), fire);
  require(
    area.piece(3)?.health == 4 &&
        area.piece(4) == null &&
        area.piece(5) == null &&
        area.piece(6)?.health == 2 &&
        area.b.hand.length == 1 &&
        area.piece(2)?.health == 20,
    '交叉弹幕: friendly fire, HQ damage or unsuppressed death',
  );
  final stripped = play(table([night], foes: [g, 'china.sunan', other]), night);
  require(
    stripped.piece(3)?.attack == 1 &&
        stripped.piece(3)?.resistance == 0 &&
        stripped.piece(4)?.resistance == 0 &&
        !stripped.piece(4)!.suppressed &&
        stripped.piece(5)?.attack == 1 &&
        stripped.a.hand.length == 2,
    '夜间照明: remove all levels, no generic suppression',
  );
  final next = play(act(stripped, const EndTurn()), g);
  require(
    next.piece(30)?.health == 1,
    'Removing resistance must break the next entry bonus',
  );
  final noMass = play(table([night], foes: [other]), night);
  require(
    noMass.a.hand.length == 1 && noMass.piece(3)?.attack == 1,
    '夜间照明: fallback',
  );
  final sweep = play(
    table([raid], friends: [g], foes: ['china.sunan', p, other]),
    raid,
  );
  require(
    sweep.piece(3)?.health == 2 &&
        sweep.piece(4) == null &&
        sweep.piece(5) == null &&
        sweep.piece(6)?.health == 1 &&
        sweep.b.hand.length == 1,
    '交通线遮断: remove resistance group first',
  );
  final ordinary = play(table([raid], foes: [p, other]), raid);
  require(
    ordinary.piece(3)?.health == 2 &&
        !ordinary.piece(3)!.suppressed &&
        ordinary.piece(4)?.health == 1,
    '交通线遮断: no mass',
  );
  // Obtain the mark at runtime. Checking the card's faction or name is incorrect.
  final state = table([night], foes: [other, other, 'aif.sparrow']);
  final marked = state.copyWith(
    pieces: [
      for (final u in state.pieces)
        if (u.uid == 3 || u.uid == 5)
          u.copyWith(resistance: 2, traits: {...u.traits, Trait.resistance})
        else
          u,
    ],
  );
  final hidden = play(marked, night);
  require(
    hidden.piece(3)?.resistance == 0 &&
        hidden.piece(5)?.resistance == 2 &&
        hidden.a.hand.length == 1,
    'Covert targets must stay hidden and not affect the count',
  );
  stdout.writeln(
    'Five resistance orders: single, stacked, mass, next entry, non-resistance, covert and friendly scenarios passed.',
  );
}

void mechanics() {
  const bike = 'japan.bicycle', cycle = 'japan.cycleVan', car = 'japan.sidecar';
  require(
    rules[bike].health == 2 &&
        rules['japan.rifle38'].operation == 0 &&
        rules['japan.gun92'].operation == 0,
    'Japanese curve not updated',
  );
  final one = act(play(table([car], credits: 2), car), const Advance(30, 0));
  require(
    one.piece(30)?.attack == 2 && one.a.credits == 0,
    '跟进 triggered without support',
  );
  var s = table([bike, car], credits: 4);
  s = act(play(s, bike), const Advance(30, 0));
  s = act(play(s, car), const Advance(31, 1));
  require(
    s.piece(31)?.attack == 3 && s.piece(31)?.health == 2 && s.a.credits == 0,
    '跟进 must work on an occupied friendly front',
  );
  s = act(s, const Attack(31, 2));
  require(
    s.piece(2)?.health == 17,
    'Light column failed to attack after advancing',
  );
  // Both units below have a printed 1K operation. The deployment condition
  // and the observer must each create a playable zero-cost variant.
  const spear = 'japan.spearGun', slim = 'japan.slim';
  final battery = act(
    table([slim], friends: [spear, bike], credits: 2),
    const Advance(4, 0),
  );
  require(
    rules[battery.piece(3)!.cardId].operation == 0,
    '先遣步兵炮分队 did not follow a march',
  );
  final thrust = act(play(battery, slim), const Advance(30, 1));
  require(
    thrust.a.credits == 0 &&
        rules[thrust.piece(30)!.cardId].operation == 0 &&
        rules[play(table([slim]), slim).piece(30)!.cardId].operation == 1,
    '仕林河 deployment condition',
  );
  final recon = play(
    table(['japan.ki36'], friends: [bike], front: {3}),
    'japan.ki36',
  );
  require(
    recon.a.hand.length == 1 &&
        play(table(['japan.ki36']), 'japan.ki36').a.hand.isEmpty,
    '九八式直协侦察机 should draw only with a friendly front',
  );
  final estate = play(
    table(['japan.estate'], foes: [bike], front: {3}),
    'japan.estate',
  );
  require(
    estate.piece(30)!.has(Trait.shock) &&
        !play(
          table(['japan.estate']),
          'japan.estate',
        ).piece(30)!.has(Trait.shock),
    '橡林搜索班 shock granted outside its condition',
  );
  final line = play(
    table(['japan.trackRush'], friends: [cycle, 'japan.haGo'], front: {3}),
    'japan.trackRush',
  );
  require(
    line.piece(3)?.attack == 3 &&
        line.piece(4)?.attack == rules['japan.haGo'].attack &&
        line.a.hand.length == 1,
    '沿线疾行: cost or line',
  );
  final bridge = play(
    table(['japan.planks'], friends: ['japan.gun92']),
    'japan.planks',
    at: 3,
  );
  require(
    bridge.piece(3)!.has(Trait.blitz) && bridge.piece(3)?.attack == 3,
    '抢修栈桥: blitz',
  );
  final ford = play(
    table(['japan.cutWire'], foes: ['japan.ford'], front: {3}),
    'japan.cutWire',
    at: 3,
  );
  require(ford.b.hand.length == 2, '涉渡尖兵: front-line death draw');
  final beach = act(
    table([], main: 'pacific', friends: ['pacific.marines']),
    const Advance(3, 0),
  );
  require(
    beach.piece(3)?.health == 4 && beach.piece(1)?.health == 22,
    '滩头 first entry',
  );
  final repeat = act(
    table([], main: 'pacific', friends: [bike, 'pacific.marines'], front: {3}),
    const Advance(4, 1),
  );
  require(
    repeat.piece(4)?.health == 3 && repeat.piece(1)?.health == 20,
    '滩头 stacking',
  );
  final landing = act(
    play(table(['pacific.reef'], friends: [cycle]), 'pacific.reef', at: 3),
    const Advance(3, 0),
  );
  require(
    landing.piece(3)?.health == 2 &&
        landing.piece(1)?.health == 22 &&
        landing.piece(3)!.has(Trait.blitz),
    '越过珊瑚礁 must grant a functioning scripted keyword',
  );
  final lift = play(
    table(['seac.chindits'], main: 'seac', friends: ['seac.dakota']),
    'seac.chindits',
  );
  require(lift.a.hand.length == 1, '空投: no draw');
  final alone = play(table(['seac.iaf'], main: 'seac'), 'seac.iaf');
  require(alone.a.hand.isEmpty, '空投 counted its own aircraft');
  final support = table(['aif.bearers'], main: 'aif', friends: ['aif.pib']);
  final hurt = support.copyWith(
    pieces: [
      for (final u in support.pieces) u.uid == 3 ? u.copyWith(health: 1) : u,
    ],
  );
  require(
    play(hurt, 'aif.bearers').piece(30)!.has(Trait.blitz) &&
        !play(support, 'aif.bearers').piece(30)!.has(Trait.blitz),
    '接替 check',
  );
  final charge = act(
    table(
      [],
      main: 'fareast',
      friends: ['fareast.bt7', 'fareast.t26'],
      credits: 1,
    ),
    const Advance(3, 0),
  );
  require(
    charge.a.credits == 1,
    '纵进 must return only 1 after paying the movement cost',
  );
  final refit = play(
    table(['pacific.refit'], friends: ['pacific.wildcat'], main: 'pacific'),
    'pacific.refit',
    at: 3,
  );
  require(refit.piece(3)?.cardId == 'pacific.hellcat', 'F4F refit');
  final hidden = play(
    table(
      ['japan.hillSignal'],
      foes: [bike, cycle],
      otherHand: ['china.northeast'],
    ),
    'japan.hillSignal',
  );
  final after = play(act(hidden, const EndTurn()), 'china.northeast');
  require(
    after.a.secrets.isEmpty && after.piece(30) == null,
    '前哨示警: stopped deployment',
  );
  stdout.writeln(
    'Tempo, new keyword triggers, counter and conversion results passed.',
  );
}

void theatres() {
  const bike = 'japan.bicycle', air = 'pacific.wildcat';
  // Two mountain units arrive in order. The second always benefits from
  // the first, independently of the +1/+1 for holding the front.
  final plain = play(table(['china.mongyu'], main: 'china'), 'china.mongyu');
  final junction = play(
    table(['china.mongyu'], friends: [bike], front: {3}, main: 'china'),
    'china.mongyu',
  );
  require(
    junction.piece(30)?.cardId == 'china.yForce' &&
        junction.piece(31)?.cardId == 'china.xForce' &&
        plain.piece(30)?.attack == 3 &&
        plain.piece(31)?.attack == 5 &&
        [30, 31].every(
          (id) =>
              junction.piece(id)?.attack == plain.piece(id)!.attack + 1 &&
              junction.piece(id)?.health == plain.piece(id)!.health + 1,
        ),
    '芒友会师 must buff both arrivals',
  );
  final lift = play(
    table(['china.burmaRoute'], friends: [air], main: 'china', credits: 3),
    'china.burmaRoute',
  );
  final road = play(
    table(['china.burmaRoute'], main: 'china', credits: 3),
    'china.burmaRoute',
  );
  require(
    lift.a.capacity == 11 &&
        road.a.capacity == 11 &&
        lift.a.credits == 1 &&
        road.a.credits == 0 &&
        lift.a.hand.length == 1 &&
        road.a.hand.length == 1,
    '滇缅公路运输线 filled/empty slots',
  );
  final reef = play(
    table(
      ['pacific.strait'],
      foes: ['japan.coast', bike, 'japan.coast', 'japan.coast'],
    ),
    'pacific.strait',
    at: 4,
  );
  require(
    reef.piece(4) == null &&
        reef.piece(3)?.health == 1 &&
        reef.piece(5)?.health == 1 &&
        reef.piece(6)?.health == 3,
    '苏里高海峡 must use neighbors before destroying the target',
  );
  final monsoon = play(
    table(
      ['seac.monsoon'],
      friends: List.filled(3, 'seac.gurkha'),
      foes: ['china.sunan', 'aif.sparrow'],
      main: 'seac',
    ),
    'seac.monsoon',
  );
  require(
    monsoon.piece(6)?.health == 2 &&
        monsoon.piece(7)?.health == rules['aif.sparrow'].health &&
        monsoon.piece(2)?.health == 20,
    '季风攻势 must cap bonus damage and respect covert',
  );
  final bay = play(
    table(['aif.bay'], main: 'aif', foes: [bike], front: {3}),
    'aif.bay',
  );
  final empty = play(table(['aif.bay'], main: 'aif'), 'aif.bay');
  require(
    bay.piece(3) == null &&
        bay.piece(30) == null &&
        empty.piece(30)?.cardId == 'aif.kittyhawk',
    '米尔恩湾反击 must choose exactly one effect',
  );
  final port = play(
    table(['corridor.abadan'], friends: [air]),
    'corridor.abadan',
    at: 3,
  );
  require(
    port.a.hand.length == 1 && port.piece(3)?.attack == rules[air].attack + 2,
    '阿巴丹航空装配站',
  );
  const link = 'korea.chongqing';
  require(
    play(
              table([link], main: 'china', friends: ['china.yForce']),
              link,
            ).a.hand.length ==
            1 &&
        play(
          table([link], main: 'china', friends: [link]),
          link,
        ).a.hand.isEmpty,
    '重庆光复军总队 needs another faction',
  );
  final steppe = play(
    table(['mongol.gobi'], friends: ['fareast.t26'], main: 'fareast'),
    'mongol.gobi',
  );
  require(
    steppe.piece(30)?.cardId == 'mongol.cavalry' &&
        steppe.piece(30)!.has(Trait.blitz),
    '穿越戈壁 needs tank support',
  );
}

void catalog(KPack stock, KPack mod, KPack old) {
  final previous = stock.withMod(old.restoreStockAssets(stock));
  final combined = presets(pack, strict: true);
  final current = presets(mod, strict: true);
  final oldCodes = presets(old, strict: true).map((d) => d.code);
  final cards = mod.rules.cards.values;
  final sides = mod.rules.factions.values;
  require(
    cards.length == 561 &&
        cards.where((c) => c.collectible).length == 528 &&
        cards.where((c) => c.token).length == 27 &&
        mod.rules.mainFactions.length == 6 &&
        sides.length == 16,
    'Wrong faction or card count',
  );
  require(
    current.length == 25 &&
        current.every((d) => combined.any((p) => p.code == d.code)) &&
        oldCodes.every(
          (code) =>
              current.any((d) => d.code == code) &&
              Deck.fromCode(code, rules).code == code,
        ),
    'Previous presets or deck codes were lost',
  );
  require(
    pack.restoredCatalog == null &&
        hashBytes(stock.files['assets/training.json']!) ==
            hashBytes(pack.files['assets/training.json']!),
    'Overlay unexpectedly replaced training',
  );
  const quantities = {
    'china': 146,
    'japan': 146,
    'seac': 47,
    'pacific': 47,
    'fareast': 31,
    'aif': 31,
  };
  final icons = <String>{};
  for (final f in sides) {
    final prints = cards.where((c) => c.collectible && c.faction == f.id);
    require(
      prints.length == (quantities[f.id] ?? 8),
      'Wrong library size for ${f.id}',
    );
    if (!old.rules.factions.containsKey(f.id)) {
      final icon = pack.factionIcon(f.id);
      require(
        icon != null && icons.add(hashBytes(icon)),
        'Missing or repeated emblem ${f.id}',
      );
    }
    if (f.allyOnly) {
      require(
        !quantities.containsKey(f.id) &&
            prints.every((c) => c.rarity != Rarity.elite) &&
            current.any((d) => d.partner(rules) == f.id) &&
            Deck.starter(rules, f.id, 'x').inspect(rules).isNotEmpty,
        'Invalid ally ${f.id}',
      );
    } else {
      final hq = rules[f.hq];
      require(
        hq.kind == CardKind.headquarters &&
            hq.health == 20 &&
            hq.faction == f.id,
        'Invalid HQ ${f.id}',
      );
      Deck.starter(mod.rules, f.id, 'x').validate(mod.rules);
      require(
        current
                .where((d) => d.faction == f.id && !oldCodes.contains(d.code))
                .length ==
            3,
        'Three new presets required for ${f.id}',
      );
    }
  }
  final edits = {for (final row in rows('tuning')) row['id']: row};
  for (final c in old.rules.cards.values) {
    final id = c.id;
    final expected = {...c.toJson(), ...?edits[id]};
    require(
      canonicalJson(expected) == canonicalJson(mod.rules[id].toJson()) &&
          old.name(id) == mod.name(id) &&
          old.description(id) == mod.description(id) &&
          canonicalJson(old.style(id).toJson()) ==
              canonicalJson(mod.style(id).toJson()),
      'Unrelated change to $id',
    );
  }
  final seen = <String>{};
  for (final c in cards.where((c) => !old.rules.cards.containsKey(c.id))) {
    final style = pack.style(c.id);
    require(
      style.art.startsWith('ap-') &&
          seen.add('${style.art}/${style.index}') &&
          pack.artwork(c.id) != null &&
          pack.name(c.id) != c.id &&
          c.dependencies.every(rules.cards.containsKey),
      'Bad new print ${c.id}',
    );
    for (final key in c.keywords.keys) {
      final name = rules.definitions[key]!.name;
      require(
        name.allMatches(pack.description(c.id)).length == 1,
        'Missing or duplicate $key on ${c.id}',
      );
    }
  }
  require(icons.length == 14 && seen.length == 272, 'Missing visual assets');
  MatchHello hello(KPack p) => MatchHello(
    matchId: 'asia',
    rulesHash: p.networkRulesHash,
    cosmeticHash: p.cosmeticHash,
    stateHash: 'initial',
  );
  final peer = stock.withMod(
    KPack.decode(mod.encode()).restoreStockAssets(stock),
  );
  final local = hello(pack);
  require(
    local.compare(MatchHello.fromJson(hello(peer).toJson())) ==
            Handshake.compatible &&
        local.compare(hello(previous)) == Handshake.wrongRules &&
        local.compare(hello(stock)) == Handshake.wrongRules,
    'Rules agreement failure',
  );
  stdout.writeln(
    '528 collectible cards, 6 HQ, 10 allies, 25 presets, legacy codes and handshake passed.',
  );
}

void allPlays(KPack mod, KPack old) {
  final changed = rows('tuning').map((e) => e['id']).toSet();
  var played = 0;
  for (final c in mod.rules.cards.values) {
    if (!c.collectible ||
        old.rules.cards.containsKey(c.id) && !changed.contains(c.id))
      continue;
    final main = rules.factions[c.faction]!.allyOnly ? 'pacific' : c.faction;
    final t = table(
      [c.id],
      main: main,
      enemy: main == 'china' ? 'japan' : 'china',
      friends: ['pacific.wildcat', 'japan.bicycle'],
      foes: ['china.northeast', 'china.pk36'],
      front: {4},
    );
    final next = play(t, c.id);
    if (c.kind == CardKind.counter) {
      require(
        next.a.secrets.contains(c.id) && next.b.secrets.isEmpty,
        'Failed to arm ${c.id}',
      );
    }
    played++;
  }
  require(played == 272, 'Unexpected playable count $played');
  stdout.writeln(
    'All 268 new and 4 tuned cards played and replayed with consistent results.',
  );
}

void counters(KPack mod, KPack old) {
  final pending = mod.rules.cards.values
      .where(
        (c) => c.kind == CardKind.counter && !old.rules.cards.containsKey(c.id),
      )
      .map((c) => c.id)
      .toSet();
  require(pending.length == 26, 'Wrong number of new counters');
  void run(List<String> ids, MatchState Function(String) trigger) {
    for (final id in ids) {
      final result = trigger(id);
      require(
        pending.remove(id) && result.b.secrets.isEmpty,
        'Missed trigger: $id',
      );
    }
  }

  const bike = 'japan.bicycle';
  run(
    [
      'china.huitong',
      'seac.mud',
      'knil.kboat',
      'siam.island',
      'mongol.ford',
      'fareast.searchlight',
      'pacific.pt',
    ],
    (id) => act(table([], friends: [bike], secrets: [id]), const Advance(3, 0)),
  );
  run(
    [
      'aif.bathurst',
      'seac.cover',
      'fareast.shumshu',
      'pacific.samar',
      'levant.damascus',
    ],
    (id) => act(
      table([], friends: [bike], front: {3}, secrets: [id]),
      const Attack(3, 2),
    ),
  );
  run(
    ['phil.boats', 'indochina.column', 'nzforce.leander'],
    (id) => act(
      table([], friends: [bike], foes: [bike], front: {4}, secrets: [id]),
      const Attack(3, 4),
    ),
  );
  run(
    ['pacific.screen'],
    (id) => act(
      table([], friends: ['pacific.hellcat'], secrets: [id]),
      const Attack(3, 2),
    ),
  );
  run([
    'aif.scramble',
    'pacific.picket',
  ], (id) => play(table(['japan.ki36'], secrets: [id]), 'japan.ki36'));
  run([
    'japan.hillSignal',
    'seac.block',
  ], (id) => play(table([bike], friends: [bike, bike], secrets: [id]), bike));
  run(
    ['seac.radio', 'aif.jaywick', 'burma.kSignal', 'korea.watch'],
    (id) => play(
      table(['japan.map', bike, bike, bike], secrets: [id]),
      'japan.map',
    ),
  );
  run(['pacific.submarine', 'corridor.railhead'], (id) {
    final result = play(
      table(['fareast.transsib'], secrets: [id]),
      'fareast.transsib',
    );
    require(
      result.a.capacity == (id == 'pacific.submarine' ? 10 : 11) &&
          result.b.capacity == (id == 'corridor.railhead' ? 11 : 10) &&
          result.b.hand.length == 2,
      'Incorrect slot changes: $id',
    );
    return result;
  });
  require(pending.isEmpty, 'Untested reactions: $pending');
  // Covert deployments have an empty playedKind. They must pass through,
  // just like orders and private counter declarations.
  const signal = 'japan.hillSignal';
  for (final id in ['japan.radio', 'aif.sparrow', 'japan.map']) {
    final before = table([id], friends: [bike, bike], secrets: [signal]);
    final after = play(before, id);
    require(
      after.b.secrets.contains(signal) &&
          (id != 'japan.radio' || after.a.secrets.contains(id)),
      '前哨示警 must ignore $id',
    );
  }
  require(
    play(
      table([bike], friends: [bike, 'aif.sparrow'], secrets: [signal]),
      bike,
    ).b.secrets.contains(signal),
    '前哨示警 counted a hidden unit',
  );
  stdout.writeln('All 26 new reactions triggered on live actions.');
}

void replay(KPack stock, KPack mod) {
  final independent = stock.withMod(
    KPack.decode(mod.encode()).restoreStockAssets(stock),
  );
  final peer = GameEngine(independent.rules);
  final ai = Opponent(rules, level: Difficulty.officer);
  final decks = presets(mod, strict: true);
  var actions = 0;
  for (final (i, left) in decks.indexed) {
    final right = decks[(i + 8) % decks.length];
    final seed = 1940 + i;
    var s = game.start(left.loadout, right.loadout, seed: seed);
    var t = peer.start(
      Deck.fromCode(left.code, independent.rules).loadout,
      Deck.fromCode(right.code, independent.rules).loadout,
      seed: seed,
    );
    final id = 'asia-$i';
    while (s.phase != Phase.finished && s.revision < 600) {
      final action = ai.choose(game.view(s, s.active));
      final msg = ActionEnvelope(
        matchId: id,
        sequence: s.revision + 1,
        playerId: s.active,
        beforeHash: s.hash,
        action: action,
      );
      final copy = ActionEnvelope.fromJson(
        asJson(readJson(jsonBytes(msg.toJson()))),
      );
      require(
        copy.matchId == id &&
            copy.sequence == t.revision + 1 &&
            copy.beforeHash == t.hash &&
            copy.playerId == t.active,
        'Out of order at $i/${t.revision}',
      );
      final here = game.apply(s, s.active, action);
      final there = peer.apply(t, copy.playerId, copy.action);
      require(
        here.accepted && there.accepted && here.state.hash == there.state.hash,
        'Peer divergence at $i/${t.revision}',
      );
      s = here.state;
      t = there.state;
      actions++;
    }
    require(
      s.winner != null && t.winner == s.winner,
      'Replay did not finish: ${left.name}',
    );
  }
  stdout.writeln(
    'All ${decks.length} presets replayed ($actions actions), both clients agreed.',
  );
}

void main(List<String> args) {
  final stock = read(
    args.elementAtOrNull(0) ?? '.validator/assets/harbor.kpack',
  );
  final mod = read(args.elementAtOrNull(1) ?? archive);
  final old = read(release);
  pack = stock.withMod(mod.restoreStockAssets(stock));
  game = GameEngine(rules);
  catalog(stock, mod, old);
  volunteer();
  resistance();
  mechanics();
  theatres();
  allPlays(mod, old);
  counters(mod, old);
  replay(stock, mod);
}
