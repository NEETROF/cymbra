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

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../analytics/usage_actions.dart';
import '../services/catalog_service.dart';
import '../services/connectivity_service.dart';
import 'catalog_criteria.dart';
import 'contributed_scores.dart';
import 'drums_access.dart';
import 'favorite_scores.dart';
import 'instrument_context.dart';
import 'music_data_epoch.dart';
import 'saved_catalog_scores.dart';
import 'score_catalog.dart';
import 'score_collections.dart';
import 'score_preview_playback.dart';
import 'search_text.dart';
import 'usage_tracking_notifier.dart';

export 'catalog_criteria.dart';

part 'catalog_search_notifier.freezed.dart';
part 'catalog_search_notifier.g.dart';

/// Why the catalogue could not be read, in the two ways the player is told.
enum CatalogProblem { offline, outage }

/// The parts of the catalogue, side by side above the list.
enum CatalogPlace { catalogue, favorites, mine }

/// What would be found without one filter, when nothing is with it.
typedef WithoutFilter = ({
  CatalogFilter filter,
  List<CatalogEntry> entries,
  int total,
});

/// The catalogue as shown: what is asked for, the pages received, the piece
/// whose details are open.
@freezed
abstract class CatalogSearchState with _$CatalogSearchState {
  const CatalogSearchState._();

  const factory CatalogSearchState({
    /// "Mes partitions": the scores the player added and their favourites.
    @Default(false) bool myScoresOnly,

    /// Within "Mes partitions": the favourites, or one collection.
    @Default(false) bool favoritesOnly,
    String? collectionId,
    @Default('') String query,
    @Default(CatalogCriteria()) CatalogCriteria criteria,

    /// The instrument being played; `null` while the drums are not offered.
    ScoreInstrument? instrument,
    @Default(<CatalogEntry>[]) List<CatalogEntry> entries,

    /// Catalogue ids the player has as favourites.
    @Default(<String>{}) Set<String> savedIds,
    @Default(true) bool loading,
    @Default(false) bool loadingMore,
    @Default(true) bool hasMore,
    @Default(0) int nextOffset,

    /// Catalogue scores matching on the server, beyond the pages loaded.
    int? totalCount,
    CatalogProblem? problem,
    WithoutFilter? withoutFilter,

    /// The shelf is empty for this instrument only: the other one has scores.
    @Default(false) bool otherInstrumentOnly,

    /// The piece chosen in the list; see [selected].
    String? selectedId,
  }) = _CatalogSearchState;

  /// The number of scores found: the server's total, and the player's own ones
  /// that lead the list.
  int get displayCount {
    final total = totalCount;
    if (myScoresOnly || total == null) return entries.length;
    return entries.where((e) => e.isContributed).length + total;
  }

  CatalogPlace get place => switch ((myScoresOnly, favoritesOnly)) {
    (false, _) => CatalogPlace.catalogue,
    (true, true) => CatalogPlace.favorites,
    (true, false) => CatalogPlace.mine,
  };

  /// The filters that act on the part shown.
  CatalogCriteria get activeCriteria =>
      myScoresOnly ? criteria.forShelf : criteria;

  /// How many filters are set, the collection being one.
  int get filterCount =>
      CatalogFilter.values.where(activeCriteria.isSet).length +
      (collectionId == null ? 0 : 1);

  bool get isEmptyResult => !loading && entries.isEmpty && problem == null;

  /// The piece whose details are shown: the one chosen, else the first.
  CatalogEntry? get selected =>
      entries.where((e) => e.id == selectedId).firstOrNull ??
      entries.firstOrNull;

  /// Whether [e] is a favourite of the player.
  bool isFavorite(CatalogEntry e) =>
      e.isContributed ? e.favorite : savedIds.contains(e.catalogId);
}

/// The search of the catalogue and of the player's own shelf.
@riverpod
class CatalogSearch extends _$CatalogSearch {
  static const int _pageSize = 20;
  static const Duration _debounce = Duration(milliseconds: 300);

  Timer? _debounceTimer;

  /// Counts the searches, so the answer to an older one is dropped.
  int _search = 0;

  /// The last page asked for did not come; only the player asks again.
  bool _moreFailed = false;

  @override
  CatalogSearchState build() {
    // Starts again once the player's data is erased: following the lists is not
    // enough, as what is shown stays when they cannot be read.
    ref.watch(musicDataEpochProvider);
    ref.onDispose(() {
      _debounceTimer?.cancel();
      _search++;
    });
    // An extract belongs to the piece shown.
    listenSelf((previous, next) {
      if (previous == null || previous.selected?.id == next.selected?.id) {
        return;
      }
      unawaited(ref.read(scorePreviewPlaybackProvider.notifier).stop());
    });
    _followOwn();
    _followCollections();
    ref.listen(catalogInstrumentProvider, (previous, next) {
      if (previous == next) return;
      state = state.copyWith(
        instrument: next,
        criteria: state.criteria.forAnyInstrument,
        selectedId: null,
      );
      unawaited(_reload());
    });
    Future.microtask(_reload);
    return CatalogSearchState(instrument: ref.read(catalogInstrumentProvider));
  }

  /// The scores the player added and their favourites.
  void _followOwn() {
    // What the player owns may change here, on another screen or, for the
    // moderation, on the server: the list follows, without a loading state.
    ref.listen(myContributedScoresProvider, (_, next) {
      if (next.hasValue && !next.isLoading) unawaited(_reload(quiet: true));
    });
    ref.listen(savedCatalogScoresProvider, (_, next) {
      // A failure still carries the list from before.
      if (next.isLoading || next.hasError) return;
      if (next.valueOrNull case final saved?) {
        state = state.copyWith(savedIds: _idsOf(saved));
        if (state.myScoresOnly) unawaited(_reload(quiet: true));
      }
    });
    // Kept alive: it writes the list of favourites read back without a network,
    // and drops the offline copy of the ones given up.
    ref.listen(favoriteScoresProvider, (_, _) {});
  }

  /// The collections, and what is filed in them.
  void _followCollections() {
    // A piece filed or taken out changes what is on the shelf.
    ref.listen(filedCataloguePiecesProvider, (_, next) {
      if (next.isLoading || next.hasError || !state.myScoresOnly) return;
      unawaited(_reload(quiet: true));
    });
    // A collection deleted while it is shown.
    ref.listen(scoreCollectionsProvider, (_, next) {
      final id = state.collectionId;
      if (id == null || next.isLoading || !next.hasValue) return;
      if (next.requireValue.every((c) => c.id != id)) {
        goTo(CatalogPlace.mine);
      }
    });
  }

  /// Searches by title or composer, once the typing pauses.
  void setQuery(String query) {
    state = state.copyWith(query: query);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounce, () => unawaited(_reload()));
  }

  void setCriteria(CatalogCriteria criteria) {
    if (criteria == state.criteria) return;
    state = state.copyWith(criteria: criteria);
    unawaited(_reload());
  }

  void removeFilter(CatalogFilter filter) =>
      setCriteria(state.criteria.without(filter));

  void clearFilters() {
    if (state.filterCount == 0 && state.criteria.first == null) return;
    state = state.copyWith(
      criteria: const CatalogCriteria(),
      collectionId: null,
    );
    unawaited(_reload());
  }

  /// Shows the player's scores, or the catalogue, from another screen. The whole
  /// shelf is shown: what was just added must not be hidden by an old search.
  void setMyScoresOnly(bool value) {
    if (!value) return goTo(CatalogPlace.catalogue);
    state = state.copyWith(
      query: '',
      criteria: const CatalogCriteria(),
      selectedId: null,
    );
    if (state.place == CatalogPlace.mine && state.collectionId == null) {
      unawaited(_reload());
    } else {
      goTo(CatalogPlace.mine);
    }
  }

  /// The whole catalogue, the favourites or "Mes partitions", for the same
  /// search. A collection chosen is left.
  void goTo(CatalogPlace place) {
    if (place == state.place && state.collectionId == null) return;
    state = state.copyWith(
      myScoresOnly: place != CatalogPlace.catalogue,
      favoritesOnly: place == CatalogPlace.favorites,
      collectionId: null,
      selectedId: null,
    );
    unawaited(_reload());
  }

  /// One collection of the player.
  void showCollection(String id) {
    state = state.copyWith(
      myScoresOnly: true,
      favoritesOnly: false,
      collectionId: id,
      selectedId: null,
    );
    unawaited(_reload());
  }

  void select(CatalogEntry entry) =>
      state = state.copyWith(selectedId: entry.id);

  /// Asks everything again. The player's lists keep their failure until they
  /// are read anew, and the catalogue needs them.
  Future<void> refresh() async {
    if (ref.read(savedCatalogScoresProvider).hasError) {
      ref.read(libraryRevisionProvider.notifier).bump();
    }
    final collectionId = state.collectionId;
    if (ref.read(scoreCollectionsProvider).hasError ||
        (collectionId != null &&
            ref.read(scoresInCollectionProvider(collectionId)).hasError)) {
      ref.read(collectionsRevisionProvider.notifier).bump();
    }
    if (ref.read(myUploadsProvider).hasError) {
      await ref.read(myUploadsProvider.notifier).refresh();
    }
    await _reload();
  }

  /// Loads the first page. [quiet] keeps what is shown until the answer.
  Future<void> _reload({bool quiet = false}) async {
    // It takes the place of the search the player was typing.
    if (_debounceTimer?.isActive ?? false) quiet = false;
    _debounceTimer?.cancel();
    final search = ++_search;
    _moreFailed = false;
    if (!quiet) {
      state = state.copyWith(loading: true, problem: null, withoutFilter: null);
    }
    try {
      final next = state.myScoresOnly
          ? await _shelf()
          : await _firstPage(state.criteria);
      if (search != _search) return;
      state = next(state).copyWith(
        loading: false,
        loadingMore: false,
        problem: null,
        withoutFilter: null,
      );
      if (state.entries.isEmpty && !state.myScoresOnly) {
        await _lookWithoutFilter(search);
      }
    } catch (e) {
      debugPrint('catalogue: search failed: $e');
      final offline = await ref
          .read(connectivityServiceProvider)
          .isDefinitelyOffline();
      if (search != _search) return;
      // What is shown stays, unless it was waiting for an answer.
      if (quiet && !state.loading && state.entries.isNotEmpty) {
        state = state.copyWith(loadingMore: false);
        return;
      }
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        entries: const [],
        totalCount: null,
        problem: offline ? CatalogProblem.offline : CatalogProblem.outage,
      );
    }
  }

  Future<CatalogSearchState Function(CatalogSearchState)> _firstPage(
    CatalogCriteria criteria,
  ) async {
    final own = await ref.read(myContributedScoresProvider.future);
    final saved = await ref.read(savedCatalogScoresProvider.future);
    final page = await _page(criteria, offset: 0);
    return (CatalogSearchState state) => state.copyWith(
      savedIds: _idsOf(saved),
      entries: [
        for (final e in own)
          if (_isWanted(e) && criteria.matches(e)) e,
        for (final h in page.hits) catalogEntryFromHit(h),
      ],
      nextOffset: page.nextOffset,
      hasMore: page.hits.length >= _pageSize,
      totalCount: page.total,
    );
  }

  Future<CatalogSearchPage> _page(
    CatalogCriteria criteria, {
    required int offset,
  }) => ref
      .read(catalogServiceProvider)
      .search(
        query: state.query,
        author: criteria.author.isEmpty ? null : criteria.author,
        level: criteria.level,
        filters: criteria.toServer(state.instrument),
        limit: _pageSize,
        offset: offset,
      );

  /// What is in one collection: scores the player added, then pieces filed.
  Future<List<CatalogEntry>> _inCollection(
    String id,
    List<CatalogEntry> filed,
  ) async => [
    for (final s in await ref.read(scoresInCollectionProvider(id).future))
      contributedEntry(s),
    for (final e in filed)
      if (e.collectionIds.contains(id)) e,
  ];

  /// The player's own shelf, with the filters the app can judge itself.
  Future<CatalogSearchState Function(CatalogSearchState)> _shelf() async {
    final own = await ref.read(myContributedScoresProvider.future);
    final saved = await ref.read(savedCatalogScoresProvider.future);
    final filed = await ref.read(filedCataloguePiecesProvider.future);
    final collectionId = state.collectionId;
    final shelf = switch (state.place) {
      _ when collectionId != null => await _inCollection(collectionId, filed),
      CatalogPlace.favorites => [...own.where((e) => e.favorite), ...saved],
      // Filed is on the shelf as well, without being a favourite.
      _ => [...own, ...saved, ...filed.where((e) => !saved.contains(e))],
    };
    final criteria = state.criteria.forShelf;
    return (CatalogSearchState state) => state.copyWith(
      savedIds: _idsOf(saved),
      entries: [
        for (final e in shelf)
          if (_isWanted(e) && criteria.matches(e)) e,
      ],
      otherInstrumentOnly:
          shelf.isNotEmpty &&
          shelf.every((e) => !isOfInstrument(e, state.instrument)),
      hasMore: false,
      totalCount: null,
    );
  }

  /// Nothing found: says what is there without the first of the filters.
  Future<void> _lookWithoutFilter(int search) async {
    final filter = state.criteria.first;
    if (filter == null) return;
    try {
      final next = await _firstPage(state.criteria.without(filter));
      if (search != _search) return;
      final found = next(state);
      if (found.entries.isEmpty) return;
      state = state.copyWith(
        withoutFilter: (
          filter: filter,
          entries: found.entries,
          total: found.displayCount,
        ),
      );
    } catch (e) {
      // The empty answer stands; this was only a hint.
      debugPrint('catalogue: hint not loaded: $e');
    }
  }

  /// Adds the next page while the first ones do not fill the screen. One that
  /// failed is not asked for again: nobody would stop it.
  Future<void> fillScreen() async {
    if (!_moreFailed) await loadMore();
  }

  /// Adds the next page of the catalogue.
  Future<void> loadMore() async {
    if (state.myScoresOnly || state.problem != null) return;
    if (state.loading || state.loadingMore || !state.hasMore) return;
    final search = _search;
    state = state.copyWith(loadingMore: true);
    try {
      final page = await _page(state.criteria, offset: state.nextOffset);
      if (search != _search) return;
      _moreFailed = false;
      state = state.copyWith(
        loadingMore: false,
        entries: [
          ...state.entries,
          for (final h in page.hits) catalogEntryFromHit(h),
        ],
        nextOffset: page.nextOffset,
        hasMore: page.hits.length >= _pageSize,
        totalCount: page.total,
      );
    } catch (e) {
      // What is on screen stays; scrolling again asks again.
      debugPrint('catalogue: next page failed: $e');
      if (search != _search) return;
      _moreFailed = true;
      state = state.copyWith(loadingMore: false);
    }
  }

  /// Adds a catalogue score to the favourites or takes it out, at once on
  /// screen, then on the server.
  Future<void> toggleSave(CatalogEntry entry) async {
    final id = entry.catalogId;
    if (id == null) return;
    final wasSaved = state.savedIds.contains(id);
    void show(bool saved) => state = state.copyWith(
      savedIds: saved
          ? {...state.savedIds, id}
          : state.savedIds.difference({id}),
    );
    show(!wasSaved);
    try {
      final service = ref.read(catalogServiceProvider);
      wasSaved ? await service.remove(id) : await service.save(id);
      // The favourites listen to this and read themselves again.
      ref.read(libraryRevisionProvider.notifier).bump();
      unawaited(
        ref
            .read(usageTrackingNotifierProvider.notifier)
            .record(
              wasSaved ? UsageActions.favoriteRemove : UsageActions.favoriteAdd,
              subjectId: id,
            ),
      );
    } catch (e) {
      debugPrint('catalogue: favourite not changed: $e');
      show(wasSaved);
    }
  }

  static Set<String> _idsOf(List<CatalogEntry> saved) => {
    for (final e in saved) ?e.catalogId,
  };

  /// The words typed and the instrument, for the scores the app filters itself.
  bool _isWanted(CatalogEntry e) =>
      isOfInstrument(e, state.instrument) &&
      matchesNames(state.query, [
        e.title,
        e.composer,
        for (final n in e.localizedNames.values) ...[?n.title, ?n.composer],
      ]);
}

/// Whether [e] belongs to [instrument]'s lists. A score added before
/// instruments were recorded is a piano one: hiding it under both would lose it.
bool isOfInstrument(CatalogEntry e, ScoreInstrument? instrument) =>
    instrument == null ||
    (e.instrument ?? ScoreInstrument.keyboard) == instrument;

/// The instrument the catalogue is for: the one of the menu, once the player
/// has a choice.
@riverpod
ScoreInstrument? catalogInstrument(Ref ref) => !ref.watch(drumsEnabledProvider)
    ? null
    : switch (ref.watch(effectiveInstrumentContextProvider)) {
        AppInstrument.drums => ScoreInstrument.percussion,
        AppInstrument.keyboard => ScoreInstrument.keyboard,
      };
