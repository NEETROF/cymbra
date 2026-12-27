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

import '../components/form_choices.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/score_upload_service.dart' show RightsBasis;
import '../state/score_catalog.dart';
import '../theme/cymbra_metrics.dart';

/// What the player declares before adding [count] scores: their level, where
/// they come from, and that it is accurate. Nothing is chosen in advance: the
/// three are the player's own statements.
///
/// The callbacks are null while the scores are being sent.
class ImportDeclaration extends StatelessWidget {
  const ImportDeclaration({
    super.key,
    required this.count,
    required this.level,
    required this.basis,
    required this.certified,
    required this.enabled,
    required this.onLevel,
    required this.onBasis,
    required this.onCertified,
  });

  final int count;
  final PracticeLevel? level;
  final RightsBasis? basis;
  final bool certified;
  final bool enabled;
  final ValueChanged<PracticeLevel> onLevel;
  final ValueChanged<RightsBasis> onBasis;
  final ValueChanged<bool> onCertified;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final origins = [
      (
        RightsBasis.privateUse,
        l10n.importPersonal,
        l10n.importPersonalHint(count),
      ),
      (RightsBasis.author, l10n.importAuthor, l10n.importProposable(count)),
      (
        RightsBasis.publicDomain,
        l10n.importPublicDomain,
        l10n.importProposable(count),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormSection(
          title: l10n.importLevel(count),
          child: SegmentedChoice<PracticeLevel>(
            values: PracticeLevel.values,
            selected: level,
            labelOf: (level) => level.localizedLabel(l10n),
            onSelected: enabled ? onLevel : null,
          ),
        ),
        SizedBox(height: compact ? 9 : 31),
        FormSection(
          title: l10n.importOrigin(count),
          child: Column(
            spacing: compact ? 2 : 6,
            children: [
              for (final (value, title, text) in origins)
                ChoiceTile(
                  title: title,
                  text: text,
                  selected: basis == value,
                  onPressed: enabled ? () => onBasis(value) : null,
                ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 24),
        AgreementCheck(
          text: l10n.importCertify(count),
          checked: certified,
          onChanged: enabled ? onCertified : null,
        ),
      ],
    );
  }
}
