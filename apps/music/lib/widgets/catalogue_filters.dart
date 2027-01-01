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
import '../components/search_field.dart';
import '../l10n/gen/app_localizations.dart';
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

/// The filters above the list: each opens the panel, or is removed once set.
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
    void open() => ref
        .read(cataloguePanelProvider.notifier)
        .show(CataloguePanelPage.filters);
    return Row(
      spacing: Gaps.sm,
      children: [
        if (inCollection)
          const CollectionPill()
        else
          FilterPill(
            key: const Key('hub-pill-collection'),
            label: l10n.catalogueCollection,
            selected: false,
            trailing: Icons.keyboard_arrow_down,
            onPressed: open,
          ),
        for (final filter in shown)
          if (criteria.isSet(filter))
            _SetPill(criteria, filter)
          else
            FilterPill(
              key: Key('hub-pill-${filter.name}'),
              label: names[filter]!,
              selected: false,
              trailing: Icons.keyboard_arrow_down,
              onPressed: open,
            ),
      ],
    );
  }
}

/// Opens every filter, and says how many are set.
///
/// Drawings: `Refonte-rangee-*-mobile`.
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
    // One answer at most; the one chosen is given up by choosing it again.
    List<Widget> oneOf<T>(
      List<T> values,
      T? current,
      String Function(T) labelOf,
      CatalogCriteria Function(T?) apply,
    ) => [
      for (final value in values)
        answer(
          labelOf(value),
          value == current,
          apply(value == current ? null : value),
        ),
    ];

    final level = (
      label: l10n.catalogueLevel,
      answers: oneOf(
        PracticeLevel.values,
        criteria.level,
        (v) => v.localizedLabel(l10n),
        (v) => criteria.copyWith(level: v),
      ),
    );
    final rhythm = (
      label: l10n.scoreHubFastestNote,
      answers: oneOf(
        const [4, 8, 16],
        criteria.maxNoteValue,
        (v) => _noteLabel(l10n, v),
        (v) => criteria.copyWith(maxNoteValue: v),
      ),
    );
    final size = drums
        ? (
            label: l10n.catalogueKitPieces,
            answers: oneOf(
              KitSize.values,
              criteria.kit,
              (v) => switch (v) {
                KitSize(:final max?) => l10n.catalogueKitMax(max),
                KitSize(:final min) => l10n.catalogueKitMin(min!),
              },
              (v) => criteria.copyWith(kit: v),
            ),
          )
        : (
            label: l10n.catalogueRange,
            answers: oneOf(
              const [12, 24],
              criteria.maxAmbitusSemitones,
              (v) => l10n.catalogueOctavesMax(v ~/ 12),
              (v) => criteria.copyWith(maxAmbitusSemitones: v),
            ),
          );
    final tempo = (
      label: l10n.scoreHubTempo,
      answers: oneOf(
        TempoBand.values,
        criteria.tempo,
        (v) => _tempoLabel(l10n, v),
        (v) => criteria.copyWith(tempo: v),
      ),
    );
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
        level,
        if (drums) ...[size, rhythm] else ...[rhythm, size],
        tempo,
        if (contains.answers.isNotEmpty) contains,
        composer,
      ],
      clear: TextButton(
        onPressed: state.filterCount == 0 ? null : search.clearFilters,
        child: Text(l10n.catalogueClearAll),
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
