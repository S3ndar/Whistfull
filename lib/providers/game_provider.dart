import 'package:flutter/material.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:whistly/models/game.dart';
import 'package:whistly/models/game_player_ref.dart';
import 'package:whistly/models/player.dart';
import 'package:whistly/models/round.dart';
import 'package:whistly/scoring_settings.dart';
import 'package:whistly/stats/achievements.dart';
import 'package:whistly/utils/hive_recovery.dart';

class GameProvider extends ChangeNotifier {
  static const String _boxName = 'games_box';
  static const String _stateBoxName = 'app_state_box';
  Box<Game>? _gamesBox;
  Box? _appStateBox;
  Game? _activeGame;
  int _dealerIndex = 0;

  Game? get activeGame => _activeGame;
  int get dealerIndex => _dealerIndex;
  List<Game> get allGames => _gamesBox?.values.toList() ?? [];

  /// Games to show in history/stats: every game that has actually ended,
  /// i.e. is not the currently active game. This reduces to "not the
  /// active game" rather than also checking `dateEnded`/`isComplete`
  /// because of the migration case below — those fields cannot be used
  /// to *exclude* anything here.
  ///
  /// Migration note: games saved by app versions before `dateEnded` and
  /// `isComplete` existed have NEITHER field set on disk, even if they
  /// were played to a genuine finish — old code never wrote them. If this
  /// getter only trusted the new fields, every one of a user's pre-upgrade
  /// games would silently disappear from their history the moment they
  /// update the app. Such legacy games simply can't be told apart from
  /// "finished" vs "abandoned" — they show in history without an
  /// Abandoned badge, matching pre-5.2 behaviour exactly.
  List<Game> get completedGames =>
      _gamesBox?.values.where((g) => g.id != _activeGame?.id).toList() ?? [];

  int get pointMultiplier => _activeGame?.pointMultiplier ?? 1;

  GamePlayerRef? get currentDealer =>
      _activeGame != null ? _activeGame!.players[_dealerIndex] : null;

  // ALTERATIONS.md (round 2) D1 — Solo Slim detection walks every round
  // of every game, so it must never run inside a build method. Cached
  // here instead, invalidated at every place that already calls
  // notifyListeners() because the game list or the active game changed
  // (recomputeFromRounds, endGame, abandonGame, and the box load in
  // init) — never inside build().
  Map<String, List<SoloSlim>>? _slimCache;
  // `?activeGame` (null-aware spread) parses fine for flutter
  // analyze/test (the SDK's own front end), but the `analyzer` package
  // build_runner/hive_generator depend on (pinned older than the Dart
  // SDK) can't parse null-aware spread elements yet and fails the
  // whole codegen step with a syntax error — the `if` form below is
  // the same result, understood by every analyzer version.
  Map<String, List<SoloSlim>> get soloSlimsByPlayer =>
      // ignore: use_null_aware_elements
      _slimCache ??= soloSlims([...completedGames, if (activeGame != null) activeGame!]);

  /// True if the most recent attempt to persist a game to Hive failed
  /// (disk full, box mid-compaction, etc). The in-memory state the UI
  /// shows is always up to date regardless — this only says whether that
  /// state has actually reached disk yet. Cleared back to false on the
  /// next successful write.
  bool lastSaveFailed = false;

  /// `Box.put` returns a Future that can reject; every write in this
  /// class is otherwise fire-and-forget (nothing here is async), so an
  /// unhandled rejection would otherwise vanish — the round/game looks
  /// saved in the UI but silently isn't on disk. This just makes sure a
  /// failure is at least logged and observable via [lastSaveFailed]
  /// rather than disappearing.
  void _persist(Game game) {
    _gamesBox!.put(game.id, game).then((_) {
      if (lastSaveFailed) {
        lastSaveFailed = false;
        notifyListeners();
      }
    }).catchError((e) {
      debugPrint('GameProvider: failed to persist game ${game.id}: $e');
      lastSaveFailed = true;
      notifyListeners();
    });
  }

  Future<void> init() async {
    try {
      _gamesBox = await Hive.openBox<Game>(_boxName);
      _appStateBox = await Hive.openBox(_stateBoxName);

      if (_gamesBox == null || _appStateBox == null) return;

      final activeId = _appStateBox?.get('activeGameId');
      if (activeId != null) {
        _activeGame = _gamesBox?.get(activeId);
        if (_activeGame != null) {
          // Recalculate dealer index based on rounds played (dealer rotates clockwise)
          _dealerIndex =
              _activeGame!.rounds.length % _activeGame!.players.length;
        }
      }
    } catch (e) {
      debugPrint('Error initializing GameProvider: $e');
      // Only reset the boxes when the error indicates a genuinely
      // unreadable/incompatible on-disk schema. A transient error should
      // leave the boxes null (and the app degraded) rather than wipe data.
      if (isUnrecoverableHiveError(e)) {
        try {
          await Hive.deleteBoxFromDisk(_boxName);
          _gamesBox = await Hive.openBox<Game>(_boxName);
          _appStateBox = await Hive.openBox(_stateBoxName);
          _appStateBox!.delete('activeGameId');
        } catch (inner) {
          debugPrint('Critical Hive error resetting boxes: $inner');
        }
      }
    }
    _slimCache = null;
    notifyListeners();
  }

  void startGame(List<Player> players, {required ScoringSettings settings}) {
    _dealerIndex = 0;
    _activeGame = Game(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      dateStarted: DateTime.now(),
      // PLAN.md B4: snapshot id+name only, never the live Player objects —
      // see GamePlayerRef's doc comment for why.
      playerRefs: players.map((p) => GamePlayerRef(id: p.id, name: p.name)).toList(),
      // Snapshot the live scoring settings so history keeps reading the
      // values that were actually in force when this game was played,
      // even if the user changes settings afterwards.
      scoringSnapshot: settings.toSnapshot(),
    );
    // Explicitly add to box and mark as active
    _persist(_activeGame!);
    _appStateBox!.put('activeGameId', _activeGame!.id);
    notifyListeners();
  }

  // Finalizes the game as a genuine finish, clearing active status.
  void endGame() {
    if (_activeGame != null) {
      _activeGame!.dateEnded = DateTime.now();
      _activeGame!.isComplete = true;
      _persist(_activeGame!);
    }
    _activeGame = null;
    _appStateBox!.delete('activeGameId');
    _slimCache = null;
    notifyListeners();
  }

  /// Ends the active game without recording a winner. Unlike `endGame()`,
  /// `isComplete` stays false — `dateEnded` alone marks it as ended, so
  /// `completedGames` still shows it in history while the UI can flag it
  /// with an "Abandoned" badge instead of treating it as a normal finish.
  void abandonGame() {
    if (_activeGame != null) {
      _activeGame!.dateEnded = DateTime.now();
      _persist(_activeGame!);
    }
    _activeGame = null;
    _appStateBox!.delete('activeGameId');
    _slimCache = null;
    notifyListeners();
  }

  Map<String, int> addRound({
    required String contractType,
    required String declarerId,
    String? partnerId,
    required int tricksWon,
    required int agreedTricks,
    required bool miserieSuccess,
    bool partnerMiserieSuccess = true,
    required ScoringSettings settings,
    String? trump,
  }) {
    if (_activeGame == null) return {};

    final deltas = <String, int>{};
    for (var p in _activeGame!.players) {
      deltas[p.id] = 0;
    }

    bool success = false;
    final dealerId = currentDealer?.id ?? declarerId;

    switch (contractType) {
      case 'Ask & Join':
        success = tricksWon >= agreedTricks;
        final base = settings.askAndJoinBase; // 2
        final escalatedBase = base + (agreedTricks - 8);
        // ALTERATIONS.md A1: the margin scales in BOTH directions — a
        // failed contract used to discard how far short it fell (bidding
        // 8 and taking 5 cost the same as taking 7). `.abs()` on the
        // difference restores the missing half of the shape; `success`
        // (via _applyTeam) still decides the sign.
        final margin = (tricksWon - agreedTricks).abs();
        var totalPoints = escalatedBase + margin;
        // A3: taking all 13 tricks doubles the round, BEFORE the Rondpas
        // multiplier below — Round.multiplier must keep meaning "Rondpas
        // multiplier only".
        if (settings.slimBonusEnabled && tricksWon == 13) totalPoints *= 2;
        _applyTeam(deltas, declarerId, partnerId, totalPoints, success);
        break;

      case 'Trull':
        success = tricksWon >= agreedTricks;
        final base = settings.trull; // 4 (ALTERATIONS.md A2)
        final margin = (tricksWon - agreedTricks).abs(); // A1
        var totalPoints = base + margin;
        if (settings.slimBonusEnabled && tricksWon == 13) totalPoints *= 2; // A3
        _applyTeam(deltas, declarerId, partnerId, totalPoints, success);
        break;

      case 'Solo':
        success = tricksWon >= agreedTricks;
        final base = settings.aloneBase; // 2
        final escalatedBase = base + (agreedTricks - 5);
        final margin = (tricksWon - agreedTricks).abs(); // A1
        var totalPoints = escalatedBase + margin;
        if (settings.slimBonusEnabled && tricksWon == 13) totalPoints *= 2; // A3
        _applySolo(deltas, declarerId, totalPoints, success);
        break;

      case 'Abondance':
        success = tricksWon >= agreedTricks;
        final base = settings.abundanceBase; // 5
        final escalatedBase = base + (agreedTricks - 9);
        final margin = (tricksWon - agreedTricks).abs(); // A1
        var totalPoints = escalatedBase + margin;
        if (settings.slimBonusEnabled && tricksWon == 13) totalPoints *= 2; // A3
        _applySolo(deltas, declarerId, totalPoints, success);
        break;

      case 'Miserie':
      case 'Open Miserie':
        final points = contractType == 'Miserie' ? settings.misere : settings.openMisere;
        if (partnerId != null) {
          final defenders = _activeGame!.players
              .map((p) => p.id)
              .where((id) => id != declarerId && id != partnerId)
              .toList();

          // Declarer (declarerId) scoring
          if (miserieSuccess) {
            deltas[declarerId] = (deltas[declarerId] ?? 0) + (points * defenders.length);
            for (var defId in defenders) {
              deltas[defId] = (deltas[defId] ?? 0) - points;
            }
          } else {
            deltas[declarerId] = (deltas[declarerId] ?? 0) - (points * defenders.length);
            for (var defId in defenders) {
              deltas[defId] = (deltas[defId] ?? 0) + points;
            }
          }

          // Partner (partnerId) scoring
          if (partnerMiserieSuccess) {
            deltas[partnerId] = (deltas[partnerId] ?? 0) + (points * defenders.length);
            for (var defId in defenders) {
              deltas[defId] = (deltas[defId] ?? 0) - points;
            }
          } else {
            deltas[partnerId] = (deltas[partnerId] ?? 0) - (points * defenders.length);
            for (var defId in defenders) {
              deltas[defId] = (deltas[defId] ?? 0) + points;
            }
          }

          success = miserieSuccess && partnerMiserieSuccess;
        } else {
          success = miserieSuccess;
          _applySolo(deltas, declarerId, points, success);
        }
        break;

      case 'Solo Slim':
        success = tricksWon >= 13;
        _applySolo(deltas, declarerId, settings.soloSlim, success); // 15
        break;
    }

    // Apply multiplier to all deltas (Rondpas stacking). This must be read
    // BEFORE the new round is appended below — it is the multiplier that
    // applies to *this* round.
    final multiplier = _activeGame!.pointMultiplier;
    deltas.updateAll((_, v) => v * multiplier);

    final round = Round(
      contractType: contractType,
      declarerId: declarerId,
      partnerId: partnerId,
      tricksWon: tricksWon,
      scoreDeltas: deltas,
      success: success,
      dealerId: dealerId,
      agreedTricks: agreedTricks,
      trump: trump,
      multiplier: multiplier,
    );
    _activeGame!.rounds.add(round);

    // Recompute cumulative totals, dealer index and the pending Rondpas
    // multiplier purely from the round list (also persists + notifies).
    recomputeFromRounds();

    return deltas;
  }

  /// Records a "Rondpas" (all pass) round: advances dealer and doubles next multiplier.
  void addPassRound() {
    if (_activeGame == null) return;

    final dealerId = currentDealer?.id ?? _activeGame!.players[0].id;
    final emptyDeltas = <String, int>{
      for (var p in _activeGame!.players) p.id: 0
    };

    final round = Round(
      contractType: 'Pass',
      declarerId: dealerId, // use dealer as reference
      tricksWon: 0,
      scoreDeltas: emptyDeltas,
      success: true,
      dealerId: dealerId,
      agreedTricks: 0,
    );
    _activeGame!.rounds.add(round);

    // Recompute cumulative totals, dealer index and the pending Rondpas
    // multiplier purely from the round list (also persists + notifies).
    recomputeFromRounds();
  }

  /// Recomputes cumulative totals, dealer index and the pending Rondpas
  /// multiplier purely from the round list. Single source of truth.
  void recomputeFromRounds() {
    if (_activeGame == null) return;

    // Reset every player's total, then re-sum each round's scoreDeltas.
    // scoreDeltas are already stored post-multiplier — do NOT re-apply it.
    for (var p in _activeGame!.players) {
      _activeGame!.totalScores[p.id] = 0;
    }
    for (var round in _activeGame!.rounds) {
      round.scoreDeltas.forEach((playerId, delta) {
        _activeGame!.totalScores[playerId] =
            (_activeGame!.totalScores[playerId] ?? 0) + delta;
      });
    }

    // Dealer rotates by one seat per round (Rondpas rounds included).
    _dealerIndex =
        _activeGame!.rounds.length % _activeGame!.players.length;

    // Pending multiplier = 2 ^ (trailing consecutive Rondpas rounds).
    // A real contract resets the streak (and therefore the multiplier) to 1.
    int trailingPasses = 0;
    for (var round in _activeGame!.rounds.reversed) {
      if (round.contractType == 'Pass') {
        trailingPasses++;
      } else {
        break;
      }
    }
    final exponent = trailingPasses > 10 ? 10 : trailingPasses;
    _activeGame!.pointMultiplier = 1 << exponent;

    _persist(_activeGame!);
    _slimCache = null;
    notifyListeners();
  }

  /// Removes the most recent round and restores all derived state.
  bool undoLastRound() {
    if (_activeGame == null || _activeGame!.rounds.isEmpty) return false;
    _activeGame!.rounds.removeLast();
    recomputeFromRounds();
    return true;
  }

  /// Removes the round at [index] and restores all derived state.
  bool deleteRound(int index) {
    if (_activeGame == null) return false;
    if (index < 0 || index >= _activeGame!.rounds.length) return false;
    _activeGame!.rounds.removeAt(index);
    recomputeFromRounds();
    return true;
  }

  void _applyTeam(
    Map<String, int> deltas,
    String declarerId,
    String? partnerId,
    int points,
    bool success,
  ) {
    // Null-aware element syntax (`?partnerId`) isn't parseable by the `analyzer`
    // version build_runner/hive_generator bundle (3.4.0, vs SDK 3.13.0); this
    // `if` form is the version-safe equivalent.
    // ignore: use_null_aware_elements
    final playingTeam = [declarerId, if (partnerId != null) partnerId];
    final defendingTeam = _activeGame!.players
        .map((p) => p.id)
        .where((id) => !playingTeam.contains(id))
        .toList();

    if (success) {
      for (var id in playingTeam) {
        deltas[id] = (deltas[id] ?? 0) + points;
      }
      for (var id in defendingTeam) {
        deltas[id] = (deltas[id] ?? 0) - points;
      }
    } else {
      for (var id in playingTeam) {
        deltas[id] = (deltas[id] ?? 0) - points;
      }
      for (var id in defendingTeam) {
        deltas[id] = (deltas[id] ?? 0) + points;
      }
    }
  }

  void _applySolo(
    Map<String, int> deltas,
    String declarerId,
    int points,
    bool success,
  ) {
    final defenders = _activeGame!.players
        .map((p) => p.id)
        .where((id) => id != declarerId)
        .toList();

    if (success) {
      deltas[declarerId] =
          (deltas[declarerId] ?? 0) + (points * defenders.length);
      for (var id in defenders) {
        deltas[id] = (deltas[id] ?? 0) - points;
      }
    } else {
      deltas[declarerId] =
          (deltas[declarerId] ?? 0) - (points * defenders.length);
      for (var id in defenders) {
        deltas[id] = (deltas[id] ?? 0) + points;
      }
    }
  }

  Future<void> clearAllData() async {
    await _gamesBox?.clear();
    await _appStateBox?.clear();
    _activeGame = null;
    _dealerIndex = 0;
    notifyListeners();
  }
}
