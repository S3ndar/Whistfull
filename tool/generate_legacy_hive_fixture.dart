// Run this ONCE, against the hive/hive_generator dependency versions that
// are actually shipping to users, to (re)produce the committed fixture box
// files under test/fixtures/legacy_hive_box/.
//
// UPGRADE.md Phase 4 requires proving — not assuming — that a box written
// by the shipped hive build opens correctly under hive_ce with every game,
// player, round and score intact. This script is the "shipped build" half
// of that proof: it writes a representative games_box + players_box using
// whatever package:hive is currently pinned in pubspec.yaml. The other half
// (test/hive_ce_migration_fixture_test.dart) opens these same files back up
// under whatever is pinned after the migration and asserts the data
// survived unchanged.
//
// Only re-run this if the model schema changes (a new @HiveField) and the
// fixture needs to cover the new field — not as part of routine migration
// work, since that would make the fixture "prove" compatibility with itself
// rather than with the real on-disk format already on users' devices.
//
// Usage: dart run tool/generate_legacy_hive_fixture.dart
import 'dart:io';

import 'package:hive/hive.dart';
import 'package:whistly/models/game.dart';
import 'package:whistly/models/game_player_ref.dart';
import 'package:whistly/models/player.dart';
import 'package:whistly/models/round.dart';

Future<void> main() async {
  final outDir = Directory('test/fixtures/legacy_hive_box');
  if (outDir.existsSync()) outDir.deleteSync(recursive: true);
  outDir.createSync(recursive: true);

  Hive.init(outDir.path);
  Hive.registerAdapter(PlayerAdapter());
  Hive.registerAdapter(GameAdapter());
  Hive.registerAdapter(RoundAdapter());
  Hive.registerAdapter(GamePlayerRefAdapter());

  final alice = Player(id: 'p-alice', name: 'Alice', gamesPlayed: 12, isFavorite: true);
  final bob = Player(id: 'p-bob', name: 'Bob', gamesPlayed: 3, isFavorite: false);
  final carol = Player(id: 'p-carol', name: 'Carol', gamesPlayed: 0, isFavorite: false);

  final playersBox = await Hive.openBox<Player>('players_box');
  await playersBox.put(alice.id, alice);
  await playersBox.put(bob.id, bob);
  await playersBox.put(carol.id, carol);

  final roster = [
    const GamePlayerRef(id: 'p-alice', name: 'Alice'),
    const GamePlayerRef(id: 'p-bob', name: 'Bob'),
    const GamePlayerRef(id: 'p-carol', name: 'Carol'),
  ];

  final completedGame = Game(
    id: 'g-completed',
    dateStarted: DateTime.utc(2026, 1, 5, 20, 0),
    playerRefs: roster,
    pointMultiplier: 2,
    scoringSnapshot: {'p-alice': 100, 'p-bob': 100, 'p-carol': 100},
    dateEnded: DateTime.utc(2026, 1, 5, 22, 30),
    isComplete: true,
  );
  completedGame.rounds = [
    Round(
      contractType: 'Ask & Join',
      declarerId: 'p-alice',
      partnerId: 'p-bob',
      tricksWon: 8,
      scoreDeltas: {'p-alice': 5, 'p-bob': 5, 'p-carol': -10},
      success: true,
      dealerId: 'p-alice',
      agreedTricks: 8,
      trump: 'hearts',
      multiplier: 1,
    ),
    Round(
      contractType: 'Solo',
      declarerId: 'p-carol',
      partnerId: null,
      tricksWon: 6,
      scoreDeltas: {'p-alice': 6, 'p-bob': 6, 'p-carol': -12},
      success: true,
      dealerId: 'p-bob',
      agreedTricks: 6,
      trump: 'no trump',
      multiplier: 1,
    ),
    Round(
      contractType: 'Rondpas',
      declarerId: '',
      partnerId: null,
      tricksWon: 0,
      scoreDeltas: {'p-alice': 0, 'p-bob': 0, 'p-carol': 0},
      success: false,
      dealerId: 'p-carol',
      agreedTricks: 0,
      trump: null,
      multiplier: 2,
    ),
  ];
  completedGame.totalScores = {'p-alice': 111, 'p-bob': 111, 'p-carol': 78};

  final abandonedGame = Game(
    id: 'g-abandoned',
    dateStarted: DateTime.utc(2026, 2, 1, 9, 0),
    playerRefs: [
      const GamePlayerRef(id: 'p-alice', name: 'Alice'),
      const GamePlayerRef(id: 'p-bob', name: 'Bob'),
    ],
    dateEnded: DateTime.utc(2026, 2, 1, 9, 15),
  );
  abandonedGame.rounds = [
    Round(
      contractType: 'Miserie',
      declarerId: 'p-bob',
      tricksWon: 0,
      scoreDeltas: {'p-alice': -3, 'p-bob': 9},
      success: true,
      dealerId: 'p-alice',
      agreedTricks: 0,
      multiplier: 1,
    ),
  ];
  abandonedGame.totalScores = {'p-alice': -3, 'p-bob': 9};

  final gamesBox = await Hive.openBox<Game>('games_box');
  await gamesBox.put(completedGame.id, completedGame);
  await gamesBox.put(abandonedGame.id, abandonedGame);

  await playersBox.flush();
  await gamesBox.flush();
  await Hive.close();

  // Strip the .lock files Hive leaves behind — they're recreated on open
  // and committing them is pointless churn.
  for (final f in outDir.listSync()) {
    if (f.path.endsWith('.lock')) f.deleteSync();
  }

  stdout.writeln('Wrote fixture box files to ${outDir.path}:');
  for (final f in outDir.listSync()) {
    stdout.writeln('  ${f.path}');
  }
}
