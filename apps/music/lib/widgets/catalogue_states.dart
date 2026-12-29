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
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/piece_tile.dart';
import '../components/state_panels.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/catalog_search_notifier.dart';
import '../state/on_device_scores.dart';
import '../state/score_catalog.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'catalogue_filters.dart';
import 'score_card.dart';

/// [entry] as a tile that is played at once.
class EntryTile extends StatelessWidget {
  const EntryTile({
    super.key,
    required this.entry,
    required this.subtitle,
    required this.onOpen,
  });

  final CatalogEntry entry;
  final String subtitle;
  final ValueChanged<CatalogEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = entry.displayTitle(l10n);
    return PieceTile(
      openingNotes: entry.openingNotes,
      drums: entry.instrument == ScoreInstrument.percussion,
      timeSignature: entry.timeSig,
      title: title,
      subtitle: subtitle,
      playLabel: l10n.cataloguePlayTitle(title),
      onPlay: () => onOpen(entry),
    );
  }
}

/// A title over a list, and what is said at the end of its line.
class _Heading extends StatelessWidget {
  const _Heading(this.title, {this.end, this.size = TitleSize.s26});

  final String title;
  final String? end;
  final TitleSize size;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Padding(
      padding: compact
          ? const EdgeInsets.symmetric(vertical: 6)
          : const EdgeInsets.only(top: 21, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: context.type.title(compact ? TitleSize.s16 : size),
            ),
          ),
          if (end case final end?)
            Text(
              end,
              style: context.type.muted(
                compact ? TextSize.s13 : TextSize.s15,
                weight: FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }
}

/// The catalogue cannot be read: why, and what can still be played.
///
/// Drawings: `Refonte-etat-hors-*`, `Refonte-etat-panne-*`.
class CatalogueUnreachable extends ConsumerWidget {
  const CatalogueUnreachable({
    super.key,
    required this.problem,
    required this.onOpen,
  });

  final CatalogProblem problem;
  final ValueChanged<CatalogEntry> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final entries = ref.watch(onDeviceScoresProvider).valueOrNull ?? const [];
    final offline = problem == CatalogProblem.offline;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: NoticeBanner(
            icon: offline ? Icons.wifi_off : Icons.cloud_off,
            title: offline ? l10n.catalogueOffline : l10n.catalogueOutage,
            text: switch ((offline, compact)) {
              (true, true) => l10n.catalogueStillPlayable,
              (true, false) => l10n.catalogueOfflineText,
              (false, true) => l10n.catalogueOutageShort,
              (false, false) => l10n.catalogueOutageText,
            },
            action: ElevatedButton.icon(
              key: const Key('hub-retry'),
              onPressed: ref.read(catalogSearchProvider.notifier).refresh,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: _Heading(
            l10n.catalogueOnDevice,
            end: compact
                ? l10n.scoreHubResultsCount(entries.length)
                : l10n.catalogueOnDeviceCount(entries.length),
          ),
        ),
        SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: compact ? 10 : 18,
            mainAxisSpacing: compact ? 10 : 24,
            mainAxisExtent:
                (compact ? 77 : 238) + PieceTile.wordsHeight(context),
          ),
          itemCount: entries.length,
          itemBuilder: (_, i) => EntryTile(
            entry: entries[i],
            subtitle: scoreSubtitle(entries[i], l10n),
            onOpen: onOpen,
          ),
        ),
        const SliverPadding(padding: EdgeInsets.only(bottom: Gaps.xl)),
      ],
    );
  }
}

/// Nothing answers the search; what one filter less would give.
///
/// Drawings: `Refonte-etat-aucun-*`.
class CatalogueNoResult extends ConsumerWidget {
  const CatalogueNoResult({super.key, required this.onOpen});

  final ValueChanged<CatalogEntry> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final state = ref.watch(catalogSearchProvider);
    final hint = state.withoutFilter;
    final value = hint == null
        ? null
        : filterValue(l10n, state.criteria, hint.filter);
    final notice = EmptyState(
      small: hint != null,
      staffAt: hint == null ? .3 : (compact ? .21 : .27),
      title: _title(l10n, state),
      text: hint == null
          ? l10n.catalogueTryOther
          : l10n.catalogueWaiting(hint.total),
      actions: [
        if (hint != null)
          FilledButton.icon(
            key: const Key('hub-remove-filter'),
            onPressed: () => ref
                .read(catalogSearchProvider.notifier)
                .removeFilter(hint.filter),
            icon: const Icon(Icons.close),
            label: Text(l10n.catalogueRemoveFilter(value!)),
          ),
      ],
    );
    if (hint == null) return notice;
    final columns = compact ? 2 : 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: notice),
        _Heading(l10n.catalogueWithoutFilter, size: TitleSize.s24),
        SizedBox(
          height:
              context.byFormat(phone: 82, tablet: 224, desktop: 170) +
              PieceTile.wordsHeight(context),
          child: Row(
            spacing: compact ? 10 : 18,
            children: [
              for (var i = 0; i < columns; i++)
                Expanded(
                  child: i < hint.entries.length
                      ? EntryTile(
                          entry: hint.entries[i],
                          subtitle: _withLevel(l10n, hint.entries[i]),
                          onOpen: onOpen,
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
        const SizedBox(height: Gaps.xs),
      ],
    );
  }

  static String _title(AppLocalizations l10n, CatalogSearchState state) {
    final query = state.query.trim();
    final level = state.criteria.level;
    if (query.isEmpty) return l10n.catalogueNothingFilters;
    return level == null
        ? l10n.catalogueNothingFor(query)
        : l10n.catalogueNothingForLevel(
            query,
            level.localizedLabel(l10n).toLowerCase(),
          );
  }

  static String _withLevel(AppLocalizations l10n, CatalogEntry entry) => [
    if (scoreSubtitle(entry, l10n) case final name when name.isNotEmpty) name,
    entry.level.localizedLabel(l10n).toLowerCase(),
  ].join(', ');
}

/// Nothing on the player's shelf, or in the part of it shown.
///
/// Drawings: `Refonte-etat-mes-vide-*`.
class CatalogueEmptyShelf extends ConsumerWidget {
  const CatalogueEmptyShelf({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(catalogSearchProvider);
    final query = state.query.trim();
    if (query.isNotEmpty) {
      return EmptyState(
        title: l10n.catalogueNothingFor(query),
        text: l10n.catalogueTryOther,
      );
    }
    if (state.criteria.forShelf.first != null) {
      return EmptyState(
        title: l10n.catalogueNothingFilters,
        text: l10n.catalogueTryOther,
      );
    }
    // The scores of the other instrument are not lost: only this one has none.
    final forInstrument = state.otherInstrumentOnly
        ? l10n.catalogueNothingFor(
            state.instrument == ScoreInstrument.percussion
                ? l10n.instrumentDrums
                : l10n.instrumentKeyboard,
          )
        : null;
    final seeCatalogue = FilledButton.icon(
      onPressed: () =>
          ref.read(catalogSearchProvider.notifier).setMyScoresOnly(false),
      icon: const Icon(Icons.search),
      label: Text(l10n.catalogueSee),
    );
    if (state.collectionId != null) {
      return EmptyState(
        title: forInstrument ?? l10n.collectionsEmptyTitle,
        text: l10n.collectionsEmptyText,
        actions: [seeCatalogue],
      );
    }
    return EmptyState(
      title: forInstrument ?? l10n.catalogueMineEmpty,
      text: l10n.catalogueMineEmptyText,
      actions: [
        seeCatalogue,
        ElevatedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: Text(l10n.catalogueAddScore),
        ),
      ],
    );
  }
}
