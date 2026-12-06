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

/// Stands in for the app's file: the library as a guest sees it — the bar, the
/// Piano / Drums switch, the bundled scores grouped by level — which is all the
/// prototype has. The app's bar also leads to the catalogue, the rating deck,
/// the community, the help and the account; none of those is here.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/instrument_context.dart';
import '../state/player_preferences.dart';
import '../state/score_catalog.dart';
import '../theme/cymbra_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/instrument_context_widgets.dart';
import '../widgets/score_card.dart';
import 'open_score.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kept alive from the first screen on, as in the app.
    ref.listen(playerPreferencesProvider, (_, _) {});
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: CymbraColors.background,
      appBar: AppBar(
        title: Text(l10n.libraryTitle),
        backgroundColor: CymbraColors.surfaceContainerLowest,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(54),
          child: Align(
            alignment: Alignment.centerLeft,
            child: InstrumentSwitcher(),
          ),
        ),
      ),
      body: SafeArea(top: false, child: _shelves(context, ref)),
    );
  }

  Widget _shelves(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(scoreCatalogProvider);
    final wantsDrums =
        ref.watch(effectiveInstrumentContextProvider) == AppInstrument.drums;
    final shown = [
      for (final e in catalog)
        if ((e.instrument == ScoreInstrument.percussion) == wantsDrums) e,
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: _levelSections(
        context,
        shown,
        onOpen: (entry) => _open(context, ref, entry),
      ),
    );
  }

  /// A piano score opens in the player. A drum score is listed and says it is
  /// not played, as in the prototype: no kit is loaded here.
  static void _open(BuildContext context, WidgetRef ref, CatalogEntry entry) {
    if (entry.instrument == ScoreInstrument.percussion) {
      showAppSnackBar(
        ScaffoldMessenger.of(context),
        'Piano scores only — ${entry.title} cannot be played here.',
      );
      return;
    }
    unawaited(openScore(context, ref, entry));
  }
}

List<Widget> _levelSections(
  BuildContext context,
  List<CatalogEntry> entries, {
  required void Function(CatalogEntry) onOpen,
}) {
  final l10n = AppLocalizations.of(context);
  final widgets = <Widget>[];
  for (final level in PracticeLevel.values) {
    final inLevel = entries.where((e) => e.level == level).toList();
    if (inLevel.isEmpty) continue;
    widgets.add(
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Text(
          level.localizedLabel(l10n),
          style: const TextStyle(
            color: CymbraColors.primary,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
    widgets.add(
      GridView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 320,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 0.78,
        ),
        itemCount: inLevel.length,
        itemBuilder: (context, i) =>
            ScoreCard(entry: inLevel[i], onTap: () => onOpen(inLevel[i])),
      ),
    );
  }
  return widgets;
}
