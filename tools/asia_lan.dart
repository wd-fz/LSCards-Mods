// Optional native integration test. Run on an isolated machine with loopback.
// Use the real LAN room, with separate storage, admission and decoding per peer.
import 'dart:async';
import 'dart:io';

import 'package:lscards/ai/opponent.dart';
import 'package:lscards/core/core.dart';
import 'package:lscards/deck/presets.dart';
import 'package:lscards/network/lan.dart';
import 'package:lscards/network/room_client.dart';
import 'package:lscards/network/room_protocol.dart';
import 'package:lscards/pack/kpack.dart';
import 'package:lscards/pack/official_catalog.dart';
import 'package:lscards/state/friend_vault.dart';
import 'package:lscards/state/store.dart';

import 'build_asia.dart' show archive;

Future<void> until(RoomClient client, bool Function() finished) async {
  if (!finished()) {
    await client.changes
        .firstWhere(
          (_) =>
              finished() ||
              client.status == RoomStatus.failed ||
              client.status == RoomStatus.offline,
        )
        .timeout(const Duration(seconds: 15));
  }
  if (!finished()) throw StateError('${client.status} ${client.problem}');
}

Future<void> main(List<String> args) async {
  KPack decode(String file) => KPack.decode(File(file).readAsBytesSync());
  final stock = args.elementAtOrNull(0) ?? '.validator/assets/harbor.kpack';
  final path = args.elementAtOrNull(1) ?? archive;
  KPack open() {
    final base = decode(stock);
    return base.withMod(decode(path).restoreStockAssets(base));
  }

  final home = open(), away = open();
  final server = await LanHost.start(home);
  final one = server.ticket;
  final two = RoomTicket.fresh(one.code, address: one.address);
  final host = RoomClient(
    home,
    FriendVault(MemoryStore(), home),
    one,
    Admission.create,
    autoRetry: false,
  );
  final vault = FriendVault(MemoryStore(), away);
  var guest = RoomClient(away, vault, two, Admission.join, autoRetry: false);
  try {
    await host.connect();
    await until(host, () => host.status == RoomStatus.lobby);
    await guest.connect();
    await until(guest, () => guest.status == RoomStatus.lobby);
    const rounds = [('分割战线', '滇西反攻'), ('疾行纵队', '重庆联络线'), ('草原骑兵群', '重返吕宋')];
    for (final (i, (left, right)) in rounds.indexed) {
      final a = presets(home, strict: true).singleWhere((d) => d.name == left);
      final b = presets(away, strict: true).singleWhere((d) => d.name == right);
      if (i == 0) {
        host.setReady(a);
        guest.setReady(b);
        await until(host, () => host.canStart);
        host.start();
      } else {
        host.again(true, deck: a);
        guest.again(true, deck: b);
      }
      await until(host, () => host.live && !host.betweenRounds);
      await until(guest, () => guest.live && !guest.betweenRounds);
      final first = Opponent(home.rules, level: Difficulty.officer);
      final second = Opponent(away.rules, level: Difficulty.officer);
      while (!host.betweenRounds && host.sequence < 600) {
        final atHome = host.session!.active == Side.a;
        final turn = (atHome ? host : guest).session!;
        final next = host.sequence + 1;
        final action = next <= 2
            ? Mulligan()
            : (atHome ? first : second).choose(turn.view!);
        // Pace real requests below the room's normal per-connection limit.
        await Future<void>.delayed(const Duration(milliseconds: 135));
        final result = await turn
            .submit(action)
            .timeout(const Duration(seconds: 15));
        if (!result.accepted) throw StateError('Rejected ${action.toJson()}');
        await until(host, () => host.sequence == next);
        await until(guest, () => guest.sequence == next);
        if (host.stateHash != guest.stateHash) {
          throw StateError('Diverged at $next');
        }
        if (next == 9 && i == 0 && !host.betweenRounds) {
          final hash = guest.stateHash;
          await guest.close();
          await until(host, () => host.status == RoomStatus.waiting);
          guest = RoomClient(
            open(),
            vault,
            (await vault.tickets()).single,
            Admission.resume,
            autoRetry: false,
          );
          await guest.connect();
          await until(guest, () => guest.live);
          await until(host, () => host.live);
          if (guest.stateHash != hash ||
              guest.sequence != next ||
              host.stateHash != hash) {
            throw StateError('Resumed the wrong position');
          }
          stdout.writeln('Guest reconnected with a freshly decoded library.');
        }
      }
      if (!host.betweenRounds ||
          !guest.betweenRounds ||
          host.session!.review().winner != guest.session!.review().winner) {
        throw StateError('Mismatched room result');
      }
      stdout.writeln(
        '$left vs $right, ${host.sequence} actions, ${host.stateHash}',
      );
    }
  } finally {
    await guest.close();
    await host.close();
    await server.close();
  }
}
