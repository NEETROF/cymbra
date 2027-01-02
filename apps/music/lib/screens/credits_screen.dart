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

import '../components/list_card.dart';
import '../components/page_frame.dart';
import '../components/side_list.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/bundled_credits.dart';
import '../state/included_scores.dart';
import '../state/score_catalog.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/redesign_theme.dart';
import 'licenses_screen.dart';

enum _Section { piano, drums, sounds, software }

/// The authors and licences of what comes with the app. It reads nothing from
/// the network, so it opens offline and for a guest.
///
/// Drawings: `Refonte-credits-*`.
class CreditsScreen extends ConsumerStatefulWidget {
  const CreditsScreen({super.key});

  @override
  ConsumerState<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends ConsumerState<CreditsScreen> {
  _Section _current = _Section.piano;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pieces = [...ref.watch(scoreCatalogProvider), ...lessonOnlyPieces];
    List<Widget> rowsOf({required bool drums}) => [
      for (final piece in pieces)
        if ((piece.instrument == ScoreInstrument.percussion) == drums)
          ListCreditRow(
            name: piece.displayTitle(l10n),
            author: switch (piece.arranger) {
              final arranger? => l10n.creditsArrangedBy(
                piece.displayComposer(l10n),
                arranger,
              ),
              null => piece.displayComposer(l10n),
            },
            licence: switch (bundledPieceLicences[piece.assetPath]) {
              BundledLicence.publicDomain => l10n.creditsPublicDomain,
              BundledLicence.cc0 => 'CC0',
              null => null,
            },
          ),
    ];
    final rows = {
      _Section.piano: rowsOf(drums: false),
      _Section.drums: rowsOf(drums: true),
      _Section.sounds: [
        ListCreditRow(
          name: l10n.creditsUprightPiano,
          author: l10n.creditsUprightPianoBy,
          licence: 'CC0',
        ),
        ListCreditRow(
          name: l10n.creditsDrumKit,
          author: l10n.creditsDrumKitBy,
          licence: 'MIT',
        ),
      ],
      _Section.software: [
        ListCreditRow(
          key: const Key('credits-software'),
          name: l10n.creditsSoftwareRow,
          author: l10n.creditsSoftwareRowHint,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const LicensesScreen()),
          ),
        ),
      ],
      // Drums may be switched off: no empty card then.
    }..removeWhere((_, rows) => rows.isEmpty);

    return RedesignTheme(
      child: PageFrame(
        title: l10n.creditsTitle,
        child: Builder(
          builder: (context) =>
              context.metrics.compact ? _phone(l10n, rows) : _large(l10n, rows),
        ),
      ),
    );
  }

  Widget _phone(AppLocalizations l10n, Map<_Section, List<Widget>> rows) {
    final current = rows.containsKey(_current) ? _current : rows.keys.first;
    return SideListLayout(
      values: rows.keys.toList(),
      selected: current,
      labelOf: (section) => switch (section) {
        _Section.piano => l10n.instrumentKeyboard,
        _Section.drums => l10n.instrumentDrums,
        _Section.sounds => l10n.creditsSoundsShort,
        _Section.software => l10n.creditsSoftware,
      },
      onSelected: (section) => setState(() => _current = section),
      child: _SectionCard(current, rows: rows[current]!),
    );
  }

  Widget _large(AppLocalizations l10n, Map<_Section, List<Widget>> rows) {
    final cards = [
      for (final MapEntry(:key, :value) in rows.entries)
        _SectionCard(
          key,
          rows: value,
          title: switch (key) {
            _Section.piano => l10n.creditsPianoPieces,
            _Section.drums => l10n.creditsDrumPieces,
            _Section.sounds => l10n.creditsSounds,
            _Section.software => l10n.creditsSoftware,
          },
        ),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: Gaps.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          for (var i = 0; i < cards.length; i += 2)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 20,
              children: [
                Expanded(child: cards[i]),
                Expanded(
                  child: i + 1 < cards.length
                      ? cards[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard(this.section, {required this.rows, this.title});

  final _Section section;
  final List<Widget> rows;
  final String? title;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ListCard(title: title, edge: title == null ? 4 : null, children: rows),
      if (section == _Section.sounds)
        ListNote(AppLocalizations.of(context).creditsOtherSounds),
    ],
  );
}
