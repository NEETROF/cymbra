// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, listEquals, setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenable, Ref;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import '../services/play_sync_service.dart';
import '../services/preferences_service.dart';
import 'account_pieces.dart';
import 'catalog_entry_json.dart';
import 'instrument_context.dart';
import 'music_data_epoch.dart';
import 'music_data_erasure.dart';
import 'now_provider.dart';
import 'practice_places.dart';
import 'places_unsent.dart';
import 'session_notifier.dart';
import 'sync_retry.dart';
import 'score_catalog.dart';

part 'recent_pieces.freezed.dart';
part 'recent_pieces.g.dart';

/// Where the list of [userId] is stored, or that of a guest when null.
String recentPiecesKey(String? userId) => 'recent_pieces:${userId ?? 'guest'}';

/// A finished run, and how the piece was played.
/// [id] is the same on every device, null for those of before.
/// A finished run. `muted` are the pieces of the kit left out; empty too for a run
/// from before they were kept.
typedef PieceTry = ({
  DateTime at,
  double score,
  PlayedWay way,
  Set<String> muted,
  String? id,
});

/// The best score on a part of a piece.
typedef PartBest = ({RunPart part, double score});

/// A piece the player has started at least once.
@freezed
abstract class PlayedPiece with _$PlayedPiece {
  const PlayedPiece._();

  const factory PlayedPiece({
    required CatalogEntry entry,

    /// The other ids the same piece is known under, as [CatalogEntry.id].
    @Default(<String>{}) Set<String> otherIds,
    required AppInstrument instrument,
    required DateTime playedAt,

    /// Best score on the whole piece, 0 to 100. Null while no run of the whole
    /// piece was finished: one hand, or part of the kit, does not count.
    double? best,

    /// Whether it is one of the three in progress on its instrument (change:
    /// add-music-practice-places). Never once its best freed the place.
    @Default(false) bool holdsPlace,

    /// When it took or left its place, null when it never did.
    DateTime? placeChangedAt,

    /// Whether it was given a place from the home and not played yet.
    @Default(false) bool onlyChosen,

    /// Whether a run at normal speed and without waiting reached the last step.
    /// It stays so.
    @Default(false) bool mastered,

    /// The best run of each hand, or of the kit without some of its pieces: one
    /// at most for each [PlayedWay].
    @Default(<PartBest>[]) List<PartBest> partBests,

    /// Whether it is known to have nothing for a second hand.
    @Default(false) bool oneHanded,

    /// How many runs were finished, those of a part included.
    @Default(0) int tryCount,

    /// The last of them, oldest first, at most [PlayedPiece.triesKept].
    @Default(<PieceTry>[]) List<PieceTry> tries,
  }) = _PlayedPiece;

  static const int triesKept = 20;

  /// One piece out of [same] and what is newly known of it: every id, the latest
  /// date, the highest best.
  factory PlayedPiece.joining(
    Iterable<PlayedPiece> same, {
    required CatalogEntry entry,
    Set<String> otherIds = const {},
    required AppInstrument instrument,
    required DateTime playedAt,
    double? best,
  }) {
    final bests = [?best, for (final p in same) ?p.best];
    return PlayedPiece(
      entry: entry,
      otherIds: {...otherIds, for (final p in same) ...p.ids}..remove(entry.id),
      instrument: instrument,
      playedAt: [
        playedAt,
        for (final p in same) p.playedAt,
      ].reduce((a, b) => a.isAfter(b) ? a : b),
      best: bests.isEmpty ? null : bests.reduce((a, b) => a > b ? a : b),
      holdsPlace: same.any((p) => p.holdsPlace),
      placeChangedAt: [
        for (final p in same) ?p.placeSince,
      ].fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a),
      mastered: same.any((p) => p.mastered),
      partBests: bestOfEachWay([for (final p in same) ...p.partBests]),
      oneHanded: same.any((p) => p.oneHanded),
      tryCount: same.fold(0, (sum, p) => sum + p.tryCount),
      tries: lastTries([for (final p in same) ...p.tries]),
    );
  }

  /// One for each way of playing, the latest of equal ones.
  static List<PartBest> bestOfEachWay(List<PartBest> parts) {
    final bests = <PlayedWay, PartBest>{};
    for (final part in parts) {
      final way = PlayedWay.of(part.part);
      final former = bests[way];
      if (former == null || part.score >= former.score) bests[way] = part;
    }
    return [for (final way in PlayedWay.values) ?bests[way]];
  }

  /// The last of [tries], oldest first.
  static List<PieceTry> lastTries(List<PieceTry> tries) {
    final sorted = [...tries]..sort((a, b) => a.at.compareTo(b.at));
    return sorted.length <= triesKept
        ? sorted
        : sorted.sublist(sorted.length - triesKept);
  }

  /// When its place last changed. Places from before that was kept have no date:
  /// the piece took its own when it was played.
  DateTime? get placeSince => placeChangedAt ?? (holdsPlace ? playedAt : null);

  /// With its place taken or left at [at], always later than the change before:
  /// the clock of another device may be ahead.
  PlayedPiece withPlace({required bool held, required DateTime at}) {
    final former = placeSince?.add(const Duration(milliseconds: 1));
    return copyWith(
      holdsPlace: held,
      placeChangedAt: former != null && former.isAfter(at) ? former : at,
    );
  }

  /// With one more finished run, at [at].
  PlayedPiece withRun(RunCount run, DateTime at, PracticeSteps steps) {
    final best = this.best;
    final part = run.part;
    final joined = copyWith(
      tryCount: tryCount + 1,
      tries: lastTries([
        ...tries,
        (
          at: at,
          score: run.score,
          way: run.way,
          muted: run.part?.muted ?? const {},
          id: run.id,
        ),
      ]),
      oneHanded: run.oneHanded,
      best: run.isWhole && (best == null || run.score > best)
          ? run.score
          : best,
      partBests: part == null
          ? partBests
          : bestOfEachWay([...partBests, (part: part, score: run.score)]),
      mastered: mastered || run.masters(steps),
    );
    return holdsPlace && isFreed(joined.best, steps)
        ? joined.withPlace(held: false, at: at)
        : joined;
  }

  /// The best run of a part of it, null while there is none.
  PartBest? get partBest => partBests.isEmpty
      ? null
      : partBests.reduce((a, b) => a.score >= b.score ? a : b);

  /// The [tries] its curve shows. Those with part of the kit follow the one its best
  /// score names: played without other pieces, a score says something else.
  List<PieceTry> get comparableTries {
    final named = partBests
        .where((p) => PlayedWay.of(p.part) == PlayedWay.partOfKit)
        .firstOrNull
        ?.part
        .muted;
    return [
      for (final t in tries)
        if (t.way != PlayedWay.partOfKit || setEquals(t.muted, named)) t,
    ];
  }

  /// The best run played in this [way], null while there is none.
  double? bestOf(PlayedWay way) => way == PlayedWay.whole
      ? best
      : partBests.where((p) => PlayedWay.of(p.part) == way).firstOrNull?.score;

  Set<String> get ids => {entry.id, ...otherIds};

  /// Whether its last run is the one that freed its place.
  bool justFreed(PracticeSteps steps) {
    bool frees(PieceTry t) =>
        t.way == PlayedWay.whole && isFreed(t.score, steps);
    return tries.isNotEmpty &&
        frees(tries.last) &&
        !tries.take(tries.length - 1).any(frees);
  }

  bool isAnyOf(Set<String> others) => ids.any(others.contains);
}

/// The pieces played, latest first, for the home of the redesign (change:
/// restyle-music-app): those of this device, joined by those the server knows for the
/// account (change: add-music-played-pieces). One list per account, and one for a
/// guest: nothing passes from one to the other. With the places and the scores of
/// each (change: add-music-practice-places), which meet on the devices of an account.
@Riverpod(keepAlive: true)
class RecentPieces extends _$RecentPieces {
  /// How long the first answer of the server is waited for on a device that knows
  /// no piece of the account: a player must not be welcomed as a new one.
  static const Duration firstAnswer = Duration(seconds: 2);

  Future<void> _writes = Future<void>.value();

  /// The places being told to the server after its last answer.
  Future<void> _told = Future<void>.value();
  late SyncRetry _retry;

  /// Not through [ref], which refuses between a change of account, or an erasure,
  /// and the next [build]: work that waited would then be lost.
  T _read<T>(ProviderListenable<T> provider) => ref.container.read(provider);

  @override
  Future<List<PlayedPiece>> build() async {
    ref.watch(musicDataEpochProvider);
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return _stored(null);
    final connectivity = ref.watch(connectivityServiceProvider);
    Future<void> ask() => _show(userId, after: _addAccountPieces(userId));
    _retry = SyncRetry(ref, ask);
    final online = connectivity.onOnline.listen(
      (_) => unawaited(_retry.networkIsBack()),
    );
    ref.onDispose(online.cancel);

    final pieces = await _stored(userId);
    final added = _addAccountPieces(userId);
    unawaited(_retry.during(added));
    if (pieces.isEmpty && !await connectivity.isDefinitelyOffline()) {
      final inTime = await added.timeout(firstAnswer, onTimeout: () => false);
      if (inTime) return _stored(userId);
    }
    unawaited(_show(userId, after: added));
    return pieces;
  }

  /// Adds what the server knows to the storage (change: add-music-played-pieces).
  /// Whether anything changed: never without an answer, and never when the answer
  /// is that of a former account or from before an erasure.
  Future<bool> _addAccountPieces(String userId) async {
    final epochs = _read(musicDataEpochProvider.notifier);
    final epoch = _read(musicDataEpochProvider);
    final retry = _retry;
    bool isCurrent() =>
        epochs.isNow(epoch) && _read(currentUserIdProvider) == userId;
    try {
      final erasure = _read(musicDataErasureProvider.notifier);
      if (!await erasure.ensureFresh()) {
        retry.failed();
        return false;
      }
      if (!isCurrent()) return false;
      final account = await _read(playSyncServiceProvider).playedPieces();
      final steps = _read(practiceStepsProvider);
      final changed = await _change(userId, (pieces) {
        if (!isCurrent()) return null;
        final known = {for (final p in pieces) ...p.ids};
        final merged = mergePlayedPieces(pieces, account, steps);
        return withPlacesOf(
          merged,
          steps,
          now: _read(nowFnProvider)(),
          added: {
            for (final p in merged)
              // Set aside on another device: it stays so.
              if (!p.isAnyOf(known) && p.placeChangedAt == null) p.entry.id,
          },
        );
      });
      if (isCurrent()) {
        final told = {
          for (final piece in account)
            for (final id in piece.ids) id: piece.progress?.place?.changedAt,
        };
        bool isNews(PlayedPiece p, DateTime since) =>
            !p.ids.any((id) => told[id] != null && !since.isAfter(told[id]!));
        final unsent = _read(placesUnsentProvider.notifier);
        _told = () async {
          if (!await _sendPlaces(userId, where: isNews)) return;
          retry.reset();
          await unsent.set(userId, unsent: false);
        }();
      }
      return changed;
    } catch (e) {
      // Offline, or a server that does not know the call: the device goes on alone.
      debugPrint('pieces of the account not read ($e)');
      retry.failed();
      return false;
    }
  }

  /// Sends now what the server does not have; ends once it answered, or did not.
  Future<void> syncNow() async {
    if (_read(currentUserIdProvider) == null) return;
    await future;
    await _retry.networkIsBack();
    await _told;
  }

  /// Tells the server which pieces took or left a place, for the other devices.
  /// Those it did not get are told again with the next answer, which is asked for.
  Future<bool> _sendPlaces(
    String userId, {
    required bool Function(PlayedPiece piece, DateTime since) where,
  }) async {
    final retry = _retry;
    final unsent = _read(placesUnsentProvider.notifier);
    try {
      final erasure = _read(musicDataErasureProvider.notifier);
      final epochs = _read(musicDataEpochProvider.notifier);
      final epoch = _read(musicDataEpochProvider);
      final changes = [
        for (final p in await _stored(userId))
          if (p.placeSince case final since? when where(p, since))
            PlaceChange(
              scoreId: pieceIdentityOf(p.entry, null),
              held: p.holdsPlace,
              changedAt: DateTime.fromMillisecondsSinceEpoch(
                await erasure.stamp(since),
              ),
              startedAt: p.onlyChosen ? null : p.playedAt,
            ),
      ]..sort((a, b) => b.changedAt.compareTo(a.changedAt));
      if (changes.isEmpty ||
          !epochs.isNow(epoch) ||
          _read(currentUserIdProvider) != userId) {
        return true;
      }
      await _read(
        playSyncServiceProvider,
      ).setPlaces(changes.take(PlaceChange.mostAtOnce).toList());
      return true;
    } catch (e) {
      debugPrint('places not sent ($e)');
      unawaited(unsent.set(userId, unsent: true));
      retry.failed();
      return false;
    }
  }

  /// Shows a change made here at [at], and tells the server.
  Future<void> _shown(String? userId, Future<bool> written, DateTime at) async {
    await _show(userId, after: written);
    if (userId == null || !await written) return;
    final from = DateTime.fromMillisecondsSinceEpoch(at.millisecondsSinceEpoch);
    unawaited(_sendPlaces(userId, where: (p, since) => !since.isBefore(from)));
  }

  /// [entry] was started: it becomes the latest piece, its scores are kept. It
  /// takes a place when it needs one: a free one, or that of the piece the player
  /// chose to set aside for it.
  Future<void> markPlayed(CatalogEntry entry, {required bool isPercussion}) {
    final swap = _read(pendingSwapProvider.notifier);
    final leaving = swap.leavingFor(entry.id);
    if (leaving != null) swap.clear();
    return _update(entry, isPercussion: isPercussion, leaving: leaving);
  }

  /// A [run] of [entry] was finished.
  Future<void> recordRun(
    CatalogEntry entry, {
    required bool isPercussion,
    required RunCount run,
  }) => _update(entry, isPercussion: isPercussion, run: run);

  /// Gives the place of the piece [leaving] to [arriving], which was not started:
  /// chosen on the home. Every score is kept.
  Future<void> swap({
    required String leaving,
    required CatalogEntry arriving,
    required bool isPercussion,
  }) {
    final userId = _read(currentUserIdProvider);
    final steps = _read(practiceStepsProvider);
    final at = _read(nowFnProvider)();
    final written = _change(userId, (pieces) {
      if (_read(currentUserIdProvider) != userId) return null;
      final known = pieces.any((p) => p.isAnyOf({arriving.id}));
      return withPlacesOf(
        [
          if (!known)
            PlayedPiece(
              entry: arriving,
              instrument: isPercussion
                  ? AppInstrument.drums
                  : AppInstrument.keyboard,
              playedAt: at,
              onlyChosen: true,
            ),
          for (final p in pieces)
            p.isAnyOf({leaving}) ? p.withPlace(held: false, at: at) : p,
        ],
        steps,
        now: at,
        added: {arriving.id},
      );
    });
    return _shown(userId, written, at);
  }

  Future<void> _update(
    CatalogEntry entry, {
    required bool isPercussion,
    RunCount? run,
    String? leaving,
  }) {
    final userId = _read(currentUserIdProvider);
    final steps = _read(practiceStepsProvider);
    final at = _read(nowFnProvider)();
    final written = _change(userId, (pieces) {
      // The account changed meanwhile: this run belongs to the former one.
      if (_read(currentUserIdProvider) != userId) return null;
      final same = pieces.where((p) => p.isAnyOf({entry.id})).toList();
      var now = PlayedPiece.joining(
        same,
        entry: entry,
        instrument: isPercussion ? AppInstrument.drums : AppInstrument.keyboard,
        playedAt: at,
      );
      // The other devices only know it as chosen.
      if (same.any((p) => p.onlyChosen)) {
        now = now.withPlace(held: now.holdsPlace, at: at);
      }
      if (run != null) now = now.withRun(run, at, steps);
      return withPlacesOf(
        [
          now,
          for (final p in pieces)
            if (!same.contains(p))
              leaving != null && p.isAnyOf({leaving})
                  ? p.withPlace(held: false, at: at)
                  : p,
        ],
        steps,
        now: at,
        added: {entry.id},
      );
    });
    return _shown(userId, written, at);
  }

  /// Replaces the stored pieces with [next] of them, null to leave them. One change
  /// after the other: a start and its score must not overwrite each other. From the
  /// storage, not the state: an erasure empties the storage first, and what it
  /// forgot must not be written again.
  Future<bool> _change(
    String? userId,
    List<PlayedPiece>? Function(List<PlayedPiece> pieces) next,
  ) {
    final change = _writes.then((_) async {
      try {
        final pieces = await _stored(userId);
        final changed = next(pieces);
        if (changed == null || _isSame(changed, pieces)) return false;
        await _read(preferencesServiceProvider).setString(
          recentPiecesKey(userId),
          jsonEncode([for (final p in changed) _toJson(p)]),
        );
        return true;
      } catch (e) {
        // This one is lost, the next ones are not: the chain goes on.
        debugPrint('played pieces not kept ($e)');
        return false;
      }
    });
    _writes = change;
    return change;
  }

  /// Entries are equal by id alone: their first notes are compared apart.
  static bool _isSame(List<PlayedPiece> a, List<PlayedPiece> b) {
    List<(String?, String?)> openings(List<PlayedPiece> pieces) => [
      for (final p in pieces) (p.entry.openingNotes, p.entry.timeSig),
    ];
    return listEquals(a, b) && listEquals(openings(a), openings(b));
  }

  /// Shows what is stored once [after] changed it, unless the account did too.
  Future<void> _show(String? userId, {required Future<bool> after}) async {
    if (!await after) return;
    try {
      await future;
      final pieces = await _stored(userId);
      if (_read(currentUserIdProvider) == userId) state = AsyncData(pieces);
    } catch (e) {
      debugPrint('played pieces not shown ($e)');
    }
  }

  Future<List<PlayedPiece>> _stored(String? userId) async => _decode(
    await _read(preferencesServiceProvider).getString(recentPiecesKey(userId)),
    _read(practiceStepsProvider),
  );

  static Map<String, dynamic> _toJson(PlayedPiece p) => {
    'entry': catalogEntryToJson(p.entry),
    if (p.otherIds.isNotEmpty) 'otherIds': p.otherIds.toList(),
    'instrument': p.instrument.name,
    'playedAt': p.playedAt.millisecondsSinceEpoch,
    if (p.best != null) 'best': p.best,
    // Always written: a list without it dates from before the places.
    'place': p.holdsPlace,
    if (p.placeChangedAt case final at?) 'placeAt': at.millisecondsSinceEpoch,
    if (p.onlyChosen) 'chosen': true,
    if (p.mastered) 'mastered': true,
    if (p.partBests.isNotEmpty)
      'parts': [
        for (final best in p.partBests)
          {...runPartToJson(best.part), 'score': best.score},
      ],
    if (p.oneHanded) 'oneHanded': true,
    if (p.tryCount > 0) 'tryCount': p.tryCount,
    if (p.tries.isNotEmpty)
      'tries': [
        for (final t in p.tries)
          [
            t.at.millisecondsSinceEpoch,
            t.score,
            if (t.way != PlayedWay.whole || t.id != null) t.way.name,
            if (t.id != null || t.muted.isNotEmpty) t.id,
            if (t.muted.isNotEmpty) t.muted.toList(),
          ],
      ],
  };

  static PlayedPiece _fromJson(Map<String, dynamic> j) {
    // Only the best of all the parts was kept at first, under `part`.
    final parts = [
      ?j['part'],
      ...?(j['parts'] as List?),
    ].cast<Map<String, dynamic>>();
    return PlayedPiece(
      entry: catalogEntryFromJson(j['entry'] as Map<String, dynamic>),
      otherIds: {...?(j['otherIds'] as List?)?.cast<String>()},
      instrument: AppInstrument.values.byName(j['instrument'] as String),
      playedAt: DateTime.fromMillisecondsSinceEpoch(j['playedAt'] as int),
      best: (j['best'] as num?)?.toDouble(),
      holdsPlace: j['place'] as bool? ?? false,
      placeChangedAt: switch (j['placeAt']) {
        final int at => DateTime.fromMillisecondsSinceEpoch(at),
        _ => null,
      },
      onlyChosen: j['chosen'] as bool? ?? false,
      mastered: j['mastered'] as bool? ?? false,
      partBests: [
        for (final part in parts)
          (
            part: runPartFromJson(part)!,
            score: (part['score'] as num).toDouble(),
          ),
      ],
      oneHanded: j['oneHanded'] as bool? ?? false,
      tryCount: j['tryCount'] as int? ?? 0,
      tries: [
        for (final t in (j['tries'] as List?) ?? const [])
          (
            at: DateTime.fromMillisecondsSinceEpoch((t as List)[0] as int),
            score: (t[1] as num).toDouble(),
            way: t.length < 3
                ? PlayedWay.whole
                : PlayedWay.values.byName(t[2] as String),
            id: t.length < 4 ? null : t[3] as String?,
            muted: t.length < 5 ? const {} : {...(t[4] as List).cast<String>()},
          ),
      ],
    );
  }

  /// An unreadable list counts as no list.
  static List<PlayedPiece> _decode(String? raw, PracticeSteps steps) {
    if (raw == null) return const [];
    try {
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      final pieces = [
        for (final j in list)
          if (_fromJson(j) case final p when !isFormerPiece(p.entry)) p,
      ];
      return list.any((j) => j.containsKey('place'))
          ? pieces
          : withFirstPlaces(pieces, steps);
    } catch (_) {
      return const [];
    }
  }
}

/// The pieces played, under every id they are known by.
@riverpod
Map<String, PlayedPiece> playedById(Ref ref) {
  final pieces = ref.watch(recentPiecesProvider);
  return {
    // While they are read again, they may be those of another account.
    if (!pieces.isLoading)
      for (final piece in pieces.valueOrNull ?? const <PlayedPiece>[])
        for (final id in piece.ids) id: piece,
  };
}

/// The best score of each piece, from 0 to 100, under every id it is known by. A
/// piece never finished as a whole has none.
@riverpod
Map<String, int> bestScores(Ref ref) => {
  for (final MapEntry(key: id, value: piece)
      in ref.watch(playedByIdProvider).entries)
    if (piece.best case final best?) id: shownScore(best),
};

@riverpod
Future<List<PlayedPiece>> recentPiecesOfInstrument(Ref ref) async {
  final instrument = ref.watch(effectiveInstrumentContextProvider);
  final pieces = await ref.watch(recentPiecesProvider.future);
  return [
    for (final p in pieces)
      if (p.instrument == instrument) p,
  ];
}
