// Run this with the pinned client's package_config.json. Never execute files
// inside a submission. The actual game parses the bounded archives and DSL.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:lscards/core/core.dart';
import 'package:lscards/pack/image_limits.dart';
import 'package:lscards/pack/kpack.dart';
import 'package:lscards/pack/official_catalog.dart';

void check(bool ok, String why) {
  if (!ok) throw FormatException(why);
}

Map<String, Object> inspect(KPack base, String path) {
  final mod = KPack.decode(File(path).readAsBytesSync());
  final profile = ModProfile.read(mod)..validate();
  check(profile.author.isNotEmpty, 'Missing author');
  check(mod.id != base.id && mod.rules.cards.isNotEmpty, 'Expected a mod');
  final errors = const CardLinter().check(mod.rules).where((d) => d.isError);
  if (errors.isNotEmpty) throw FormatException(errors.first.toString());
  final refs = mod.files['assets/stock-files.json'];
  if (refs != null) {
    for (final e in asJson(readJson(refs)).entries) {
      check(
        (e.key.startsWith('assets/art/') || e.key.startsWith('assets/sfx/')) &&
            !mod.files.containsKey(e.key) &&
            base.files.containsKey(e.key) &&
            hashBytes(base.files[e.key]!) == e.value,
        'Invalid stock asset',
      );
    }
  }
  for (final e in mod.files.entries) {
    if (e.key.startsWith('assets/art/')) {
      check(allowsArtwork(e.value), 'Invalid art');
    }
  }
  final overlay = base.withMod(mod.restoreStockAssets(base));
  for (final entry in mod.appearances.entries) {
    final art = overlay.style(entry.key).art;
    check(
      art.isEmpty || overlay.files.containsKey('assets/art/$art'),
      'Missing artwork',
    );
  }
  final version = profile.version.split('.').length == 2
      ? '${profile.version}.0'
      : profile.version;
  return {
    'id': mod.id,
    'title': profile.title,
    'author': profile.author,
    'version': version,
    'rulesHash': mod.rulesHash,
    // Used by the reviewer. Peers derive their own handshake hash locally.
    'networkRulesHash': overlay.networkRulesHash,
    // The optimizer may omit matching stock audio only if the *played*
    // library still has exactly the same paths and byte content.
    'mixedSfxHash': hashJson({
      for (final e in overlay.files.entries)
        if (e.key.startsWith('assets/sfx/')) e.key: hashBytes(e.value),
    }),
    'restoresHistory': overlay.restoredCatalog != null,
    'engine': mod.manifest['engine']! as int,
    'cards': mod.rules.cards.length,
    'collectible': mod.rules.cards.values.where((e) => e.collectible).length,
    'factions': mod.rules.factions.length,
  };
}

Future<void> main(List<String> args) async {
  if (args.first == '--catalog') {
    final site = Directory(args[1]);
    final catalog = await OfficialCatalog.verify(
      File.fromUri(site.uri.resolve('catalog.json')).readAsBytesSync(),
    );
    Uint8List verified(OfficialFile file) {
      final path = Uri.parse(file.url).path.substring(1);
      final bytes = File.fromUri(site.uri.resolve(path)).readAsBytesSync();
      file.verify(bytes);
      return bytes;
    }

    for (final mod in catalog.mods) {
      for (final image in mod.info.screenshots) {
        verified(image);
      }
      for (final v in mod.versions) {
        v.validate(KPack.decode(verified(v.file)));
      }
    }
    stdout.writeln(
      'Client accepted signed catalog revision ${catalog.revision}',
    );
    return;
  }
  final base = KPack.decode(File(args.first).readAsBytesSync());
  stdout.writeln(
    jsonEncode([for (final file in args.skip(1)) inspect(base, file)]),
  );
}
