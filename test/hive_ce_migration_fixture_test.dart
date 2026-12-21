// UPGRADE.md Phase 4's required proof: a box file written by the shipped
// hive 2.2.3 build (test/fixtures/legacy_hive_box/*.hive, produced by
// tool/generate_legacy_hive_fixture.dart and committed BEFORE the hive_ce
// package swap — see that commit's message) must still open correctly
// under hive_ce, with every game, player, round and score intact. This is
// not a round-trip test against data this same build wrote — it is reading
// real pre-migration bytes, which is the actual risk this migration poses
// to users' existing installs.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:whistly/models/game.dart';
import 'package:whistly/models/game_player_ref.dart';
import 'package:whistly/models/player.dart';
import 'package:whistly/models/round.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('whistly_hive_ce_fixture_test_');
    final fixtureDir = Directory('test/fixtures/legacy_hive_box');
    for (final f in fixtureDir.listSync().whereType<File>()) {
      f.copySync('${tempDir.path}/${f.uri.pathSegments.last}');
    }

    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(PlayerAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(GameAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(RoundAdapter());
    if (!Hive.isAdapterRegistered(3)) Hive.registerAdapter(GamePlayerRefAdapter());
  });

  tearDown(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('players_box written by hive 2.2.3 opens under hive_ce with every player intact', () async {
    final box = await Hive.openBox<Player>('players_box');

    expect(box.length, 3);

    final alice = box.get('p-alice')!;
    expect(alice.name, 'Alice');
    expect(alice.gamesPlayed, 12);
    expect(alice.isFavorite, true);

    final bob = box.get('p-bob')!;
    expect(bob.name, 'Bob');
    expect(bob.gamesPlayed, 3);
    expect(bob.isFavorite, false);

    final carol = box.get('p-carol')!;
    expect(carol.name, 'Carol');
    expect(carol.gamesPlayed, 0);
    expect(carol.isFavorite, false);
  });

  test('games_box written by hive 2.2.3 opens under hive_ce with every game, round and score intact', () async {
    final box = await Hive.openBox<Game>('games_box');

    expect(box.length, 2);

    final completed = box.get('g-completed')!;
    expect(completed.dateStarted, DateTime.utc(2026, 1, 5, 20, 0));
    expect(completed.dateEnded, DateTime.utc(2026, 1, 5, 22, 30));
    expect(completed.isComplete, true);
    expect(completed.pointMultiplier, 2);
    expect(completed.scoringSnapshot, {'p-alice': 100, 'p-bob': 100, 'p-carol': 100});
    expect(completed.totalScores, {'p-alice': 111, 'p-bob': 111, 'p-carol': 78});
    expect(
      completed.players.map((p) => p.id).toList(),
      ['p-alice', 'p-bob', 'p-carol'],
    );
    expect(completed.players.map((p) => p.name).toList(), ['Alice', 'Bob', 'Carol']);

    expect(completed.rounds, hasLength(3));
    final r0 = completed.rounds[0];
    expect(r0.contractType, 'Ask & Join');
    expect(r0.declarerId, 'p-alice');
    expect(r0.partnerId, 'p-bob');
    expect(r0.tricksWon, 8);
    expect(r0.scoreDeltas, {'p-alice': 5, 'p-bob': 5, 'p-carol': -10});
    expect(r0.success, true);
    expect(r0.dealerId, 'p-alice');
    expect(r0.agreedTricks, 8);
    expect(r0.trump, 'hearts');
    expect(r0.multiplier, 1);

    final r1 = completed.rounds[1];
    expect(r1.contractType, 'Solo');
    expect(r1.partnerId, isNull);
    expect(r1.trump, 'no trump');

    final r2 = completed.rounds[2];
    expect(r2.contractType, 'Rondpas');
    expect(r2.success, false);
    expect(r2.trump, isNull);
    expect(r2.multiplier, 2);

    final abandoned = box.get('g-abandoned')!;
    expect(abandoned.isComplete, false);
    expect(abandoned.dateEnded, DateTime.utc(2026, 2, 1, 9, 15));
    expect(abandoned.totalScores, {'p-alice': -3, 'p-bob': 9});
    expect(abandoned.rounds, hasLength(1));
    expect(abandoned.rounds[0].contractType, 'Miserie');
    expect(abandoned.rounds[0].partnerId, isNull);
  });
}
