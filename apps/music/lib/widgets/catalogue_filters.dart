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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/chips.dart';
import '../components/filter_panel.dart';
import '../components/piece_card.dart';
import '../components/pill_menu.dart';
import '../components/round_button.dart';
import '../components/search_field.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../state/catalog_search_notifier.dart';
import '../state/catalogue_panel.dart';
import '../state/composer_suggestions.dart';
import '../state/score_catalog.dart';
import '../state/score_collections.dart';
import '../state/search_text.dart';
import '../theme/cymbra_metrics.dart';
import 'collection_bar.dart';

/// The answer of [filter] in words, as its pill and the message that removes it
/// say it.
String filterValue(
  AppLocalizations l10n,
  CatalogCriteria criteria,
  CatalogFilter filter,
) => switch (filter) {
  CatalogFilter.level => criteria.level!.localizedLabel(l10n),
  CatalogFilter.rhythm => _noteLabel(l10n, criteria.maxNoteValue!),
  CatalogFilter.span => l10n.catalogueOctavesMax(
    criteria.maxAmbitusSemitones! ~/ 12,
  ),
  CatalogFilter.kit => switch (criteria.kit!) {
    KitSize(:final max?) => l10n.catalogueKitMaxPieces(max),
    KitSize(:final min) => l10n.catalogueKitMinPieces(min!),
  },
  CatalogFilter.tempo => _tempoLabel(l10n, criteria.tempo!),
  CatalogFilter.chords => l10n.scoreHubChords,
  CatalogFilter.tuplets => l10n.scoreHubTuplets,
  CatalogFilter.dotted => l10n.catalogueDotted,
  CatalogFilter.openHiHat => l10n.catalogueOpenHiHat,
  CatalogFilter.composer => criteria.authorName,
};

String _noteLabel(AppLocalizations l10n, int value) => switch (value) {
  4 => l10n.catalogueUpToQuarter,
  8 => l10n.catalogueUpToEighth,
  _ => l10n.catalogueUpToSixteenth,
};

String _tempoLabel(AppLocalizations l10n, TempoBand band) => switch (band) {
  TempoBand.slow => l10n.scoreHubTempoSlow,
  TempoBand.moderate => l10n.scoreHubTempoModerate,
  TempoBand.fast => l10n.scoreHubTempoFast,
};

/// One answer of a filter, and what the catalogue is asked once it is pressed.
typedef _Answer = ({
  String label,
  bool selected,
  CatalogCriteria next,
  Widget? picture,
});

/// The answers of [filter], the same in its menu and in the panel. One at most
/// is chosen, and choosing it again gives it up.
List<_Answer> _answersOf(
  AppLocalizations l10n,
  CatalogCriteria criteria,
  CatalogFilter filter,
) {
  List<_Answer> oneOf<T>(
    List<T> values,
    T? current,
    String Function(T) labelOf,
    CatalogCriteria Function(T?) apply, {
    Widget Function(T)? picture,
  }) => [
    for (final value in values)
      (
        label: labelOf(value),
        selected: value == current,
        next: apply(value == current ? null : value),
        picture: picture?.call(value),
      ),
  ];
  return switch (filter) {
    CatalogFilter.level => oneOf(
      PracticeLevel.values,
      criteria.level,
      (v) => v.localizedLabel(l10n),
      (v) => criteria.copyWith(level: v),
      picture: (v) => LevelBars(level: v.index + 1),
    ),
    CatalogFilter.rhythm => oneOf(
      const [4, 8, 16],
      criteria.maxNoteValue,
      (v) => _noteLabel(l10n, v),
      (v) => criteria.copyWith(maxNoteValue: v),
    ),
    CatalogFilter.kit => oneOf(
      KitSize.values,
      criteria.kit,
      (v) => switch (v) {
        KitSize(:final max?) => l10n.catalogueKitMax(max),
        KitSize(:final min) => l10n.catalogueKitMin(min!),
      },
      (v) => criteria.copyWith(kit: v),
    ),
    CatalogFilter.span => oneOf(
      const [12, 24],
      criteria.maxAmbitusSemitones,
      (v) => l10n.catalogueOctavesMax(v ~/ 12),
      (v) => criteria.copyWith(maxAmbitusSemitones: v),
    ),
    CatalogFilter.tempo => oneOf(
      TempoBand.values,
      criteria.tempo,
      (v) => _tempoLabel(l10n, v),
      (v) => criteria.copyWith(tempo: v),
    ),
    // Only in the panel, each with its own way to answer.
    _ => const [],
  };
}

/// The filters above the list: each opens its answers under it, or is removed
/// once set. The button at the end opens all of them.
///
/// Drawings: `Refonte-catalogue-menu-*`.
class CatalogueFilterPills extends ConsumerWidget {
  const CatalogueFilterPills({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final criteria = ref.watch(
      catalogSearchProvider.select((s) => s.activeCriteria),
    );
    final inCollection = ref.watch(
      catalogSearchProvider.select((s) => s.collectionId != null),
    );
    final drums = ref.watch(
      catalogSearchProvider.select(
        (s) => s.instrument == ScoreInstrument.percussion,
      ),
    );
    final names = {
      CatalogFilter.level: l10n.catalogueLevel,
      CatalogFilter.rhythm: l10n.catalogueRhythm,
      if (drums)
        CatalogFilter.kit: l10n.catalogueKit
      else
        CatalogFilter.span: l10n.catalogueRange,
      CatalogFilter.tempo: l10n.scoreHubTempo,
    };
    final shown = [
      ...names.keys,
      // Set in the panel, these have no pill of their own until then.
      for (final filter in CatalogFilter.values)
        if (!names.containsKey(filter) && criteria.isSet(filter)) filter,
    ];
    final search = ref.read(catalogSearchProvider.notifier);
    final pills = Row(
      spacing: Gaps.sm,
      children: [
        if (inCollection) const CollectionPill() else const _CollectionMenu(),
        for (final filter in shown)
          if (criteria.isSet(filter))
            _SetPill(criteria, filter)
          else
            PillMenu(
              pillKey: Key('hub-pill-${filter.name}'),
              label: names[filter]!,
              lines: [
                for (final answer in _answersOf(l10n, criteria, filter))
                  (
                    key: null,
                    leading: answer.picture,
                    label: answer.label,
                    onTap: () => search.setCriteria(answer.next),
                  ),
              ],
            ),
      ],
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Gaps.sm,
      children: [
        Flexible(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: pills,
          ),
        ),
        // Always in sight, however long the pills are.
        RoundButton(
          key: const Key('hub-all-filters'),
          icon: Icons.tune,
          label: l10n.catalogueAllFilters,
          quiet: true,
          onPressed: () => ref
              .read(cataloguePanelProvider.notifier)
              .show(CataloguePanelPage.filters),
        ),
      ],
    );
  }
}

/// The player's collections, and the way to manage them.
class _CollectionMenu extends ConsumerWidget {
  const _CollectionMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final collections =
        ref.watch(scoreCollectionsProvider).valueOrNull ?? const [];
    return PillMenu(
      pillKey: const Key('hub-pill-collection'),
      label: l10n.catalogueCollection,
      width: 272,
      lines: [
        for (final c in collections)
          (
            key: Key('hub-menu-${c.id}'),
            leading: const Icon(Icons.folder_outlined),
            label: c.name,
            onTap: () =>
                ref.read(catalogSearchProvider.notifier).showCollection(c.id),
          ),
      ],
      action: (
        key: const Key('hub-menu-manage'),
        leading: const Icon(Icons.settings_outlined),
        label: l10n.collectionsManageShort,
        onTap: () => unawaited(showCollectionManager(context)),
      ),
    );
  }
}

/// Opens every filter, and says how many are set.
///
/// Drawings: `Refonte-rangee-*-mobile`, `Refonte-partitions-debout-*`.
class CatalogueFiltersButton extends ConsumerWidget {
  const CatalogueFiltersButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final count = ref.watch(catalogSearchProvider.select((s) => s.filterCount));
    return FilterPill(
      key: const Key('hub-filters'),
      label: count == 0
          ? l10n.catalogueFilters
          : l10n.catalogueFiltersSet(count),
      selected: count > 0,
      leading: Icons.tune,
      // As high as the search beside it.
      height: context.isUpright ? 52 : null,
      onPressed: () => ref
          .read(cataloguePanelProvider.notifier)
          .show(CataloguePanelPage.filters),
    );
  }
}

/// The collection shown, by its name; pressing it goes back to "Mes partitions".
class CollectionPill extends ConsumerWidget {
  const CollectionPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(catalogSearchProvider.select((s) => s.collectionId));
    final collections = ref.watch(scoreCollectionsProvider).valueOrNull;
    final chosen = collections?.where((c) => c.id == id).firstOrNull;
    return FilterPill(
      key: const Key('hub-collection'),
      label: chosen?.name ?? AppLocalizations.of(context).catalogueCollection,
      selected: true,
      tight: true,
      trailing: Icons.close,
      onPressed: () =>
          ref.read(catalogSearchProvider.notifier).goTo(CatalogPlace.mine),
    );
  }
}

/// A filter that is set; pressing it removes it.
class _SetPill extends ConsumerWidget {
  const _SetPill(this.criteria, this.filter);

  final CatalogCriteria criteria;
  final CatalogFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FilterPill(
    key: Key('hub-pill-${filter.name}'),
    label: filterValue(AppLocalizations.of(context), criteria, filter),
    selected: true,
    tight: true,
    trailing: Icons.close,
    onPressed: () =>
        ref.read(catalogSearchProvider.notifier).removeFilter(filter),
  );
}

/// Every filter of the catalogue.
///
/// Drawings: `Refonte-catalogue-filtres-*`, `Refonte-batterie-catalogue-filtres-*`.
class CatalogueFilters extends ConsumerWidget {
  const CatalogueFilters({super.key});

  /// What a piece has in it, for the instrument played.
  FilterGroup _contains(
    AppLocalizations l10n,
    CatalogSearchState state,
    Widget Function(String, bool, CatalogCriteria) answer,
  ) {
    final criteria = state.criteria;
    final drums = state.instrument == ScoreInstrument.percussion;
    final shelf = state.myScoresOnly;
    return (
      label: l10n.catalogueContains,
      answers: [
        if (drums)
          answer(
            l10n.catalogueOpenHiHat,
            criteria.openHiHat,
            criteria.copyWith(openHiHat: !criteria.openHiHat),
          )
        // The app is not told these about what is on the player's shelf.
        else if (!shelf)
          answer(
            l10n.scoreHubChords,
            criteria.chords,
            criteria.copyWith(chords: !criteria.chords),
          ),
        if (!shelf)
          answer(
            l10n.scoreHubTuplets,
            criteria.tuplets,
            criteria.copyWith(tuplets: !criteria.tuplets),
          ),
        if (!drums && !shelf)
          answer(
            l10n.catalogueDotted,
            criteria.dotted,
            criteria.copyWith(dotted: !criteria.dotted),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(catalogSearchProvider);
    final search = ref.read(catalogSearchProvider.notifier);
    final panel = ref.read(cataloguePanelProvider.notifier);
    final criteria = state.criteria;
    final drums = state.instrument == ScoreInstrument.percussion;
    final collections =
        ref.watch(scoreCollectionsProvider).valueOrNull ?? const [];

    Widget answer(String label, bool selected, CatalogCriteria next) =>
        OptionChip(
          label: label,
          selected: selected,
          onPressed: () => search.setCriteria(next),
        );
    FilterGroup group(CatalogFilter filter, String label) => (
      label: label,
      answers: [
        for (final a in _answersOf(l10n, criteria, filter))
          answer(a.label, a.selected, a.next),
      ],
    );
    final rhythm = group(CatalogFilter.rhythm, l10n.scoreHubFastestNote);
    final contains = _contains(l10n, state, answer);
    final composer = (
      label: l10n.scoreHubComposerFilter,
      answers: <Widget>[
        SearchField.link(
          key: const Key('hub-filter-composer'),
          hint: l10n.catalogueComposerHint,
          query: criteria.authorName,
          onCard: true,
          onTap: () => panel.show(CataloguePanelPage.composer),
        ),
      ],
    );
    return FilterPanel(
      title: l10n.catalogueFilters,
      onClose: () => panel.show(CataloguePanelPage.details),
      lead: (
        label: l10n.catalogueCollection,
        answers: [
          for (final c in collections)
            OptionChip(
              key: Key('hub-shelf-${c.id}'),
              label: c.name,
              selected: c.id == state.collectionId,
              onPressed: () => c.id == state.collectionId
                  ? search.goTo(CatalogPlace.mine)
                  : search.showCollection(c.id),
            ),
        ],
      ),
      leadAction: TextButton.icon(
        key: const Key('hub-collections'),
        onPressed: () => unawaited(showCollectionManager(context)),
        icon: const Icon(Icons.settings_outlined, size: 20),
        label: Text(l10n.collectionsManageShort),
      ),
      groups: [
        group(CatalogFilter.level, l10n.catalogueLevel),
        if (drums) ...[
          group(CatalogFilter.kit, l10n.catalogueKitPieces),
          rhythm,
        ] else ...[
          rhythm,
          group(CatalogFilter.span, l10n.catalogueRange),
        ],
        group(CatalogFilter.tempo, l10n.scoreHubTempo),
        if (contains.answers.isNotEmpty) contains,
        composer,
      ],
      clear: TextButton(
        onPressed: state.filterCount == 0 ? null : search.clearFilters,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(l10n.catalogueClearAll, maxLines: 1),
        ),
      ),
      apply: FilledButton(
        key: const Key('hub-filters-apply'),
        onPressed: () => panel.show(CataloguePanelPage.details),
        // The number of the last answer stays while the next one is awaited.
        child: Text(l10n.catalogueShowScores(state.displayCount)),
      ),
    );
  }
}

/// Finds a composer by the first letters of the name.
///
/// Drawings: `Refonte-catalogue-compositeur-*`.
class CatalogueComposers extends ConsumerWidget {
  const CatalogueComposers({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final suggestions = ref.watch(composerSuggestionsProvider);
    final panel = ref.read(cataloguePanelProvider.notifier);

    void choose({required String author, required String name}) {
      final search = ref.read(catalogSearchProvider.notifier);
      final criteria = ref.read(catalogSearchProvider).criteria;
      search.setCriteria(criteria.copyWith(author: author, authorName: name));
      panel.show(CataloguePanelPage.details);
    }

    return NamePanel(
      title: l10n.scoreHubComposerFilter,
      onBack: () => panel.show(CataloguePanelPage.filters),
      field: SearchField(
        key: const Key('hub-composer-field'),
        hint: l10n.catalogueComposerHint,
        onCard: true,
        clearLabel: l10n.helpSearchClear,
        query: suggestions.text,
        autofocus: true,
        onChanged: ref.read(composerSuggestionsProvider.notifier).type,
        // Without a network there is nothing to choose from: what was typed is
        // searched as it is.
        onSubmitted: (text) => choose(author: text.trim(), name: text.trim()),
      ),
      message: suggestions.noMatch ? l10n.catalogueComposerNone : null,
      names: [
        for (final c in suggestions.names ?? const [])
          NameLine(
            name: c.name,
            match: _matchIn(c.name, suggestions.text),
            onTap: () => choose(author: c.author, name: c.name),
          ),
      ],
    );
  }

  /// The start of the word of [name] that answers the last word typed, whatever
  /// the accents.
  static TextRange _matchIn(String name, String typed) {
    final wanted = foldWords(typed).lastOrNull;
    if (wanted == null) return TextRange.empty;
    for (final word in RegExp(r'[^\s\-]+').allMatches(name)) {
      if (foldWords(word[0]!).join().startsWith(wanted)) {
        return TextRange(
          start: word.start,
          end: (word.start + wanted.length).clamp(0, word.end),
        );
      }
    }
    return TextRange.empty;
  }
}
