import 'dart:io';

import 'package:lscards/core/core.dart';
import 'package:lscards/pack/kpack.dart';

import 'build_asia.dart' as asia;
import 'build_japan.dart' as japan;
import 'check_asia.dart' as asiaChecks;
import 'check_japan.dart' as checks;

/// Reproduce the original combined pack from its authoring files. Use the
/// immutable 1.0.0 package for the atlases and never overwrite a release.
void main() {
  Object? source(String key) =>
      readJson(File('sources/deepshawn/$key.json').readAsBytesSync());
  final original = File('mods/deepshawn/1.0.0.kpack').readAsBytesSync();
  final art = KPack.decode(original).files;
  final rules = RuleBook.fromJson({
    'cards': source('cards'),
    'factions': source('factions'),
  });
  final ids = {...rules.cards.keys, ...rules.factions.keys};
  final looks = asJson(source('appearance'));
  final styles = {
    for (final id in ids) id: Appearance.fromJson(asJson(looks[id])),
  };
  final decks = (source('presets') as List).map(asJson).toList();
  final lessons = (source('training') as List).map(asJson).toList();
  final keys = {
    for (final id in ids)
      for (final prefix in ['name', 'text', 'auto', 'theme', 'artTheme'])
        '$prefix.$id',
    for (final d in decks) d['name'],
    for (final l in lessons) ...[
      for (final suffix in ['title', 'topic', 'hint'])
        'training.${l['id']}.$suffix',
      'ui.steps.${l['id']}',
    ],
  };
  final cn = asJson(source('manuscript'));
  final jp = asJson(source('japan'));
  final profile = ModProfile(
    id: 'deepshawn',
    title: '中国与日本',
    author: 'DeepShawn',
    version: '1.0',
    summary:
        '${rules.cards.values.where((c) => c.collectible).length} 张可组牌 · ${decks.length} 套预组 · 含中日对战训练',
  );
  profile.validate();
  final pack = KPack.create(
    id: profile.id,
    rules: rules,
    appearances: styles,
    locales: {
      'zh_CN': {
        for (final e in asJson(source('zh_CN')).cast<String, String>().entries)
          if (keys.contains(e.key)) e.key: e.value,
        ...profile.strings,
      },
    },
    assets: {
      for (final path
          in styles.values.map((v) => 'assets/art/${v.art}').toSet())
        path: art[path]!,
      'assets/presets.json': jsonBytes(decks),
      'assets/training.json': jsonBytes(lessons),
      'assets/manuscript.json': jsonBytes({...cn, 'current': jp['prior']}),
      'assets/japan.json': jsonBytes({
        ...jp,
        'current':
            '33f116f323b1ae08565a67aa9751728035531222e359bb061b006aa50ebfbe28',
      }),
    },
  );
  if (hashBytes(pack.encode()) != hashBytes(original)) {
    throw StateError('Combined pack no longer matches the original release');
  }
  stdout.writeln('Combined source and 1.0.0 match byte for byte.');

  japan.main(const []);
  checks.main(const []);
  asia.main(const []);
  asiaChecks.main(const []);
}
