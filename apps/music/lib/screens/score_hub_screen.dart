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
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/chips.dart';
import '../components/piece_card.dart';
import '../components/piece_tile.dart';
import '../components/round_button.dart';
import '../components/search_field.dart';
import '../components/segmented_tabs.dart';
import '../components/piece_panel.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../state/catalog_search_notifier.dart';
import '../state/catalogue_panel.dart';
import '../state/contributed_scores.dart';
import '../state/practice_places.dart';
import '../state/recent_pieces.dart';
import '../state/score_catalog.dart';
import '../state/session_notifier.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/catalog_access_widgets.dart';
import '../widgets/catalogue_filters.dart';
import '../widgets/catalogue_guest.dart';
import '../widgets/catalogue_piece_panel.dart';
import '../widgets/catalogue_states.dart';
import '../widgets/collection_bar.dart';
import '../widgets/library_listeners.dart';
import '../widgets/piece_facts.dart';
import '../widgets/score_card.dart';
import '../widgets/way_scores_of.dart';
import 'open_area.dart';
import 'open_score.dart';
import 'score_upload_screen.dart';

/// The catalogue: every score, or the player's own shelf, beside the piece
/// chosen in the list (change: restyle-music-app).
///
/// Drawings: `Refonte-catalogue-*`, `Refonte-batterie-catalogue-*`,
/// `Refonte-collection-*`, `Refonte-favoris-*`, `Refonte-etat-*`.
class ScoreHubScreen extends ConsumerStatefulWidget {
  const ScoreHubScreen({super.key});

  @override
  ConsumerState<ScoreHubScreen> createState() => _ScoreHubScreenState();
}

class _ScoreHubScreenState extends ConsumerState<ScoreHubScreen> {
  @override
  void initState() {
    super.initState();
    // A moderator may have answered a proposal since the list was read, and
    // nothing says so to the app.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(myUploadsProvider.notifier).refresh());
    });
  }

  @override
  Widget build(BuildContext context) {
    final member = ref.watch(canUseOnlineServicesProvider);
    return LibraryListeners(
      child: RedesignTheme(
        child: CollectionMessages(
          child: Builder(
            builder: (context) => Scaffold(
              body: SafeArea(
                bottom: false,
                minimum: _margins(context, member: member),
                child: member
                    ? _Catalogue(onOpen: _open)
                    : CatalogueGuest(
                        onOpen: _open,
                        leading: _BackButton.maybe(context),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// For a [member], the frame of a selected card reaches into the margins, and
  /// on a phone so does the place around the round button.
  static EdgeInsets _margins(BuildContext context, {required bool member}) {
    if (context.metrics.compact) {
      return EdgeInsets.fromLTRB(16, member ? 12 : 14, 16, 0);
    }
    final frame = member ? PieceCard.frame : 0.0;
    return isDesktopOrWebPlatform
        ? EdgeInsets.fromLTRB(32 - frame, 28, 32 - frame, 0)
        : EdgeInsets.fromLTRB(28 - frame, 52, 24 - frame, 0);
  }

  void _open(CatalogEntry entry) => unawaited(
    openScore(
      context,
      ref,
      entry,
      onBrowse: ref.read(canUseOnlineServicesProvider)
          ? ({required mine}) =>
                ref.read(catalogSearchProvider.notifier).setMyScoresOnly(mine)
          : null,
    ),
  );
}

/// Goes back when the catalogue was opened over another screen; an area of the
/// menu has nothing to go back to.
class _BackButton extends StatelessWidget {
  const _BackButton();

  static Widget? maybe(BuildContext context) =>
      ModalRoute.of(context)?.impliesAppBarDismissal ?? false
      ? const _BackButton()
      : null;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.arrow_back),
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onPressed: () => unawaited(Navigator.of(context).maybePop()),
  );
}

void _addScore(BuildContext context) =>
    unawaited(pushFullScreen(context, const ScoreUploadScreen()));

class _Catalogue extends ConsumerWidget {
  const _Catalogue({required this.onOpen});

  final ValueChanged<CatalogEntry> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.metrics.compact;
    final page = ref.watch(cataloguePanelProvider);
    if (compact && page != CataloguePanelPage.details) {
      return Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 14),
        child: _FilterPage(page),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact)
          const _PhoneBar()
        else if (context.isUpright)
          const _UprightBar()
        else
          const _LargeBar(),
        // Says how many free openings are left, while they are counted.
        const CatalogAccessChip(),
        SizedBox(height: compact ? 14 : (context.isUpright ? 18 : 22)),
        Expanded(child: _Content(onOpen: onOpen)),
      ],
    );
  }
}

class _FilterPage extends StatelessWidget {
  const _FilterPage(this.page);

  final CataloguePanelPage page;

  @override
  Widget build(BuildContext context) => page == CataloguePanelPage.composer
      ? const CatalogueComposers()
      : const CatalogueFilters();
}

/// Title, search and import on a line; what is shown on the next one.
class _LargeBar extends StatelessWidget {
  const _LargeBar();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      // The cards of the list keep a frame around them; the bars do not.
      padding: const EdgeInsets.symmetric(horizontal: PieceCard.frame),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ?_BackButton.maybe(context),
              Text(
                l10n.catalogueTitle,
                style: context.type.title(TitleSize.s42).copyWith(height: 1.2),
              ),
              const SizedBox(width: 48),
              Expanded(child: _Search(hint: l10n.scoreHubSearchHint)),
              const SizedBox(width: Gaps.lg),
              const _AddButton(),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            spacing: 10,
            children: [
              const _Places(),
              const Expanded(child: _Pills()),
              const _Count(),
            ],
          ),
        ],
      ),
    );
  }
}

/// The same on three lines, for a small tablet held upright: one button opens
/// all the filters.
///
/// Drawings: `Refonte-partitions-debout-*`.
class _UprightBar extends ConsumerWidget {
  const _UprightBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final filters = ref.watch(catalogSearchProvider.select(_Pills.shownIn));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PieceCard.frame),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ?_BackButton.maybe(context),
              Expanded(
                child: Text(
                  l10n.catalogueTitle,
                  style: context.type
                      .title(TitleSize.s42)
                      .copyWith(height: 1.2),
                ),
              ),
              const _AddButton(),
            ],
          ),
          const SizedBox(height: Gaps.lg),
          Row(
            spacing: 10,
            children: [
              Expanded(child: _Search(hint: l10n.scoreHubSearchHint)),
              if (filters) const CatalogueFiltersButton(),
            ],
          ),
          const SizedBox(height: 14),
          // Written smaller rather than cut, in the longer languages.
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: Gaps.md,
            children: [
              Flexible(
                child: FittedBox(fit: BoxFit.scaleDown, child: _Places()),
              ),
              _Count(),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton();

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 210, minHeight: 52),
    child: ButtonScale(
      size: ButtonSize.small,
      side: 16,
      child: ElevatedButton.icon(
        key: const Key('hub-add'),
        onPressed: () => _addScore(context),
        icon: const Icon(Icons.add, size: 20),
        label: Text(AppLocalizations.of(context).catalogueAddScore),
      ),
    ),
  );
}

/// The catalogue, the favourites, or the player's own scores.
class _Places extends ConsumerWidget {
  const _Places();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SegmentedTabs<CatalogPlace>(
      key: const Key('hub-tabs'),
      values: CatalogPlace.values,
      selected: ref.watch(catalogSearchProvider.select((s) => s.place)),
      labelOf: (place) => _placeName(l10n, place),
      onSelected: (place) => _goTo(ref, place),
    );
  }
}

/// How many scores are found, once it is known.
class _Count extends ConsumerWidget {
  const _Count();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(catalogSearchProvider);
    if (state.loading || state.problem != null || state.isEmptyResult) {
      return const SizedBox.shrink();
    }
    return Text(
      AppLocalizations.of(context).scoreHubResultsCount(state.displayCount),
      style: context.type.muted(TextSize.s15),
    );
  }
}

/// The same on one line, for a phone.
class _PhoneBar extends ConsumerWidget {
  const _PhoneBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(catalogSearchProvider);
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        spacing: Gaps.sm,
        children: [
          ?_BackButton.maybe(context),
          Expanded(child: _Search(hint: l10n.catalogueSearchShort)),
          ConstrainedBox(
            // What is typed keeps some room; the places scroll before that.
            constraints: BoxConstraints(
              maxWidth: math.max(0, constraints.maxWidth - _searchRoom),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: Gaps.sm,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: Gaps.sm,
                      children: [
                        for (final place in CatalogPlace.values)
                          if (place == state.place &&
                              state.collectionId != null)
                            const CollectionPill()
                          else
                            FilterPill(
                              key: Key('hub-place-${place.name}'),
                              label: _placeName(l10n, place),
                              selected: place == state.place,
                              onPressed: () => _goTo(ref, place),
                            ),
                      ],
                    ),
                  ),
                ),
                if (_Pills.shownIn(state)) const CatalogueFiltersButton(),
                RoundButton(
                  key: const Key('hub-add'),
                  icon: Icons.add,
                  label: l10n.catalogueAddScore,
                  onPressed: () => _addScore(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const double _searchRoom = 170;
}

String _placeName(AppLocalizations l10n, CatalogPlace place) => switch (place) {
  CatalogPlace.catalogue => l10n.catalogueTitle,
  CatalogPlace.favorites => l10n.catalogueFavorites,
  CatalogPlace.mine => l10n.scoreHubMyScores,
};

void _goTo(WidgetRef ref, CatalogPlace place) {
  ref.read(cataloguePanelProvider.notifier).show(CataloguePanelPage.details);
  ref.read(catalogSearchProvider.notifier).goTo(place);
}

class _Search extends ConsumerWidget {
  const _Search({required this.hint});

  final String hint;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SearchField(
    key: const Key('hub-search'),
    hint: hint,
    clearLabel: AppLocalizations.of(context).helpSearchClear,
    query: ref.watch(catalogSearchProvider.select((s) => s.query)),
    onChanged: ref.read(catalogSearchProvider.notifier).setQuery,
  );
}

/// The filters, on a line that scrolls.
class _Pills extends ConsumerWidget {
  const _Pills();

  /// Nothing to filter while the catalogue cannot be read or the shelf is empty.
  static bool shownIn(CatalogSearchState state) =>
      state.problem == null &&
      !(state.myScoresOnly &&
          state.isEmptyResult &&
          !state.favoritesOnly &&
          state.collectionId == null &&
          state.query.isEmpty &&
          state.criteria.forShelf.first == null &&
          !state.otherInstrumentOnly);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(catalogSearchProvider.select(shownIn))) {
      return const SizedBox.shrink();
    }
    return const CatalogueFilterPills();
  }
}

/// Under the bars: the list and its panel, or why there is none.
class _Content extends ConsumerWidget {
  const _Content({required this.onOpen});

  final ValueChanged<CatalogEntry> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.metrics.compact;
    final state = ref.watch(catalogSearchProvider);
    final page = ref.watch(cataloguePanelProvider);
    final bottom = context.byFormat<double>(phone: 14, tablet: 32, desktop: 28);
    Widget framed(Widget child) => Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 0 : PieceCard.frame,
        compact ? 0 : PieceCard.frame,
        compact ? 0 : PieceCard.frame,
        bottom,
      ),
      child: child,
    );
    if (state.problem case final problem?) {
      return Padding(
        padding: compact
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(
                PieceCard.frame,
                PieceCard.frame,
                PieceCard.frame,
                0,
              ),
        child: CatalogueUnreachable(problem: problem, onOpen: onOpen),
      );
    }
    // The filters stay open while they change what is found.
    final filtering = page != CataloguePanelPage.details;
    if (state.isEmptyResult && !filtering) {
      return framed(
        state.myScoresOnly
            ? CatalogueEmptyShelf(onAdd: () => _addScore(context))
            : CatalogueNoResult(onOpen: onOpen),
      );
    }
    final selected = state.selected;
    final panel = switch (selected) {
      _ when filtering => _FilterPage(page),
      _ when state.loading => const PieceGhost(panel: true),
      final entry? => CataloguePiecePanel(
        key: ValueKey(entry.id),
        entry: entry,
        onPlay: () => onOpen(entry),
      ),
      null => const SizedBox.shrink(),
    };
    final upright = context.isUpright;
    if (upright && filtering) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          PieceCard.frame,
          2,
          PieceCard.frame,
          bottom,
        ),
        child: panel,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (upright) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _Pieces(onOpen: onOpen)),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  PieceCard.frame,
                  Gaps.lg,
                  PieceCard.frame,
                  bottom,
                ),
                child: state.loading
                    ? SizedBox(height: 322, child: panel)
                    : ConstrainedBox(
                        // Some of the list always stays above it.
                        constraints: BoxConstraints(
                          maxHeight: constraints.maxHeight * .6,
                        ),
                        child: panel,
                      ),
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: compact ? 14 : 16,
          children: [
            Expanded(child: _Pieces(onOpen: onOpen)),
            Padding(
              padding: EdgeInsets.only(
                top: compact ? 0 : 8,
                right: compact ? 0 : PieceCard.frame,
                bottom: bottom,
              ),
              child: SizedBox(
                width: compact
                    ? (width * .48).clamp(0, 352)
                    : math.min(width * .47, 372),
                child: panel,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The list itself, a page after the other.
class _Pieces extends ConsumerWidget {
  const _Pieces({required this.onOpen});

  final ValueChanged<CatalogEntry> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final state = ref.watch(catalogSearchProvider);
    final search = ref.read(catalogSearchProvider.notifier);
    final entries = state.entries;
    // Only this list ends its cards with the scores.
    final played =
        !state.favoritesOnly &&
            state.collectionId == null &&
            !state.myScoresOnly
        ? ref.watch(playedByIdProvider)
        : const <String, PlayedPiece>{};
    // The panel of the filters is about the whole list.
    final page = ref.watch(cataloguePanelProvider);
    final selected = page == CataloguePanelPage.details
        ? state.selected?.id
        : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = compact
            ? 1
            : (constraints.maxWidth / 230).floor().clamp(1, 6);
        final low = isDesktopOrWebPlatform || context.isUpright;
        final grid = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 2,
          mainAxisSpacing: compact ? 8 : (low ? 4 : 10),
          mainAxisExtent: PieceCard.heightOf(context, paper: low ? 130 : 146),
        );
        final padding = EdgeInsets.only(bottom: compact ? 14 : 24);
        if (state.loading) {
          return Semantics(
            label: l10n.catalogueLoading,
            liveRegion: true,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              padding: padding,
              gridDelegate: grid,
              itemCount: columns * (compact ? 6 : 3),
              itemBuilder: (_, _) => const PieceGhost(),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () => ref.read(myUploadsProvider.notifier).refresh(),
          child: NotificationListener<Notification>(
            onNotification: (notification) {
              switch (notification) {
                case ScrollNotification(:final metrics)
                    when metrics.extentAfter < 320:
                  unawaited(search.loadMore());
                // On a large window the first page may leave nothing to scroll.
                case ScrollMetricsNotification(:final metrics)
                    when metrics.extentAfter < 320:
                  unawaited(search.fillScreen());
              }
              return false;
            },
            child: GridView.builder(
              // A short list is pulled to refresh as well.
              physics: const AlwaysScrollableScrollPhysics(),
              padding: padding,
              gridDelegate: grid,
              itemCount: entries.length + (state.loadingMore ? columns : 0),
              itemBuilder: (_, i) => i < entries.length
                  ? EntryCard(
                      key: ValueKey(entries[i].id),
                      entry: entries[i],
                      selected: entries[i].id == selected,
                      showTempo:
                          !state.myScoresOnly &&
                          !entries[i].isContributed &&
                          listedScore(played[entries[i].id]) == null,
                      // No room for its word beside "in part".
                      barsOnly:
                          compact &&
                          listedScore(played[entries[i].id])?.way ==
                              PlayedWay.partOfKit,
                      onPressed: () {
                        search.select(entries[i]);
                        ref
                            .read(cataloguePanelProvider.notifier)
                            .show(CataloguePanelPage.details);
                      },
                      trailing: _Mark(entry: entries[i]),
                    )
                  : const PieceGhost(),
            ),
          ),
        );
      },
    );
  }
}

/// What the end of a card says of its piece, for the part of the list shown.
class _Mark extends ConsumerWidget {
  const _Mark({required this.entry});

  final CatalogEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (favorites, collectionId, mine) = ref.watch(
      catalogSearchProvider.select(
        (s) => (s.favoritesOnly, s.collectionId, s.myScoresOnly),
      ),
    );
    if (favorites) {
      return PieceMark(
        icon: Icons.favorite,
        label: l10n.catalogueFavorite,
        tone: PieceMarkTone.accent,
      );
    }
    // Its name is already in the bar.
    if (collectionId != null) return const SizedBox.shrink();
    if (entry.isContributed) {
      final state = ownState(l10n, entry);
      return PieceMark(icon: state.icon, label: state.label, tone: state.tone);
    }
    if (mine) {
      return PieceMark(icon: Icons.check_circle, label: l10n.catalogueAccepted);
    }
    final piece = ref.watch(
      playedByIdProvider.select((played) => played[entry.id]),
    );
    if (listedScore(piece) case (:final score, :final way)) {
      final compact = context.metrics.compact;
      final whole = way == PlayedWay.whole;
      return ScoreMark(
        score: l10n.homeScore(score),
        mastered: piece!.mastered,
        mark: ListedWayMark.isFor(piece)
            ? ListedWayMark(way: way, large: !compact)
            : null,
        part: way == PlayedWay.partOfKit ? l10n.wayPartOfKit : null,
        semanticLabel: [
          whole
              ? l10n.homeScoreSpoken(score)
              : l10n.homePartScore(wayName(l10n, piece, way), score),
          if (piece.mastered) l10n.summaryMastered,
        ].join(', '),
      );
    }
    final id = entry.catalogId;
    return id == null || shippedFileOf(entry) != null
        ? const SizedBox.shrink()
        : CatalogAccessNote(catalogId: id);
  }
}
