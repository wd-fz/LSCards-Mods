// Export the labels and effects exactly as the client displays them.
import 'dart:convert';
import 'dart:io';

import 'package:lscards/core/core.dart';

import 'build.dart';

const kinds = {
  'infantry': '步兵',
  'fighter': '战斗机',
  'bomber': '轰炸机',
  'tank': '坦克',
  'artillery': '炮兵',
  'order': '指令',
  'counter': '反制',
  'headquarters': '总部',
};
const rarity = {
  'standard': '普通',
  'limited': '限定',
  'special': '特殊',
  'elite': '精英',
};
void main() {
  final rows = <List<Object>>[];
  final sheets = <String, List<Object>>{};
  final folder = Directory('$out/plates')..createSync();
  for (final key in keys) {
    final pack = readPack('$out/$key.kpack');
    final p = data(key);
    final additions = {
      for (final c in (p['cards'] as List).map(asJson)) asJson(c['rule'])['id'],
    };
    final slug = p['title'] as String;
    for (final c in pack.rules.cards.values) {
      final id = c.id;
      final style = pack.style(id);
      final source = '$key-${style.art}';
      if (!sheets.containsKey(source)) {
        final file = 'sheet${sheets.length}';
        File('${folder.path}/$file').writeAsBytesSync(pack.artwork(id)!);
        sheets[source] = [file, style.columns, style.rows];
      }
      final effects = pack.description(id);
      final descriptions = [
        for (final k in c.keywordLevels.keys)
          if (pack.rules.keywords[k] case final word?)
            if (word.description.isNotEmpty)
              '${word.name}　${word.description.replaceAll("{n}", c.keywordLevels[k].toString())}',
      ];
      final hq = c.kind == CardKind.headquarters;
      rows.add([
        slug,
        id,
        pack.name(id),
        pack.name(c.faction),
        kinds[c.kind.name]!,
        if (hq) '' else rarity[c.rarity.name]!,
        if (hq) '' else c.cost,
        if (c.kind.isUnit) c.operation else '',
        if (c.kind.isUnit) c.attack else '',
        if (hq || c.kind.isUnit) c.health else '',
        effects,
        pack.lookup('alias.$id') ?? '',
        hq
            ? '总部'
            : c.token
            ? '衍生'
            : additions.contains(id)
            ? '新增'
            : '原有',
        descriptions.join('\n'),
        sheets[source]!.first,
        style.index,
      ]);
    }
  }
  File('$out/lookup.json').writeAsStringSync(jsonEncode(rows));
  File('$out/plates.json')
      .writeAsStringSync(jsonEncode(sheets.values.toList()));
  stdout.writeln('${rows.length} preview rows, ${sheets.length} image sheets');
}
