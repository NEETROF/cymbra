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

import '../components/form_window.dart';
import '../components/message_dialog.dart';
import '../components/window_blocks.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/cymbra_theme.dart';
import '../theme/redesign_theme.dart';

/// What the propose window returns: the licence chosen, the author to credit
/// and, for a score a moderator refused, what has changed (change:
/// add-score-catalog-proposal). The right to share is required by the window,
/// so `null` means the player gave up.
typedef ScoreProposeResult = ({
  String license,
  String attribution,
  String? justification,
});

/// Proposes a score to everyone. When [rejected], the moderator's
/// [rejectionReason] is shown and the player must say what has changed.
///
/// Drawings: `Refonte-proposer-partition-*`,
/// `Refonte-proposer-partition-refusee-*`.
Future<ScoreProposeResult?> showScoreProposeDialog(
  BuildContext context, {
  bool rejected = false,
  String? rejectionReason,
}) => showCymbraDialog<ScoreProposeResult>(
  context,
  builder: (_) => RedesignTheme(
    child: _ProposeWindow(rejected: rejected, reason: rejectionReason),
  ),
);

/// The licences offered, as the server names them.
enum _License {
  free('CC0-1.0', 'CC0'),
  credit('CC-BY 4.0', 'CC BY'),
  creditAlike('CC-BY-SA 4.0', 'CC BY-SA');

  const _License(this.id, this.code);
  final String id;
  final String code;

  String labelIn(AppLocalizations l10n) => switch (this) {
    free => l10n.licenseFree,
    credit => l10n.licenseCredit,
    creditAlike => l10n.licenseCreditAlike,
  };
}

class _ProposeWindow extends StatefulWidget {
  const _ProposeWindow({required this.rejected, this.reason});

  final bool rejected;
  final String? reason;

  @override
  State<_ProposeWindow> createState() => _ProposeWindowState();
}

class _ProposeWindowState extends State<_ProposeWindow> {
  _License _license = _License.free;
  final _author = TextEditingController();
  final _changed = TextEditingController();
  bool _attested = false;

  @override
  void dispose() {
    _author.dispose();
    _changed.dispose();
    super.dispose();
  }

  bool get _ready =>
      _attested && (!widget.rejected || _changed.text.trim().isNotEmpty);

  void _choose(_License license) => setState(() => _license = license);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rejected = widget.rejected;
    final reason = widget.reason ?? '';
    return FormWindow(
      title: rejected ? l10n.scoreProposeAgain : l10n.scoreProposeTitle,
      text: rejected ? null : l10n.scoreProposeIntro,
      width: 660,
      phoneWidth: 732,
      side: [
        if (rejected)
          WindowPicker<_License>(
            label: l10n.licenseLabel,
            values: _License.values,
            selected: _license,
            labelOf: (l) => '${l.labelIn(l10n)}, ${l.code}',
            onSelected: _choose,
          ),
        WindowField(
          key: const Key('propose-author'),
          label: l10n.scoreProposeAuthor,
          controller: _author,
        ),
        WindowCheck(
          key: const Key('propose-attest'),
          label: l10n.scoreProposeAttest,
          value: _attested,
          onChanged: (value) => setState(() => _attested = value),
        ),
      ],
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('propose-submit'),
          onPressed: _ready
              ? () => Navigator.of(context).pop((
                  license: _license.id,
                  attribution: _author.text.trim(),
                  justification: rejected ? _changed.text.trim() : null,
                ))
              : null,
          child: Text(rejected ? l10n.scoreProposeAgain : l10n.proposeSubmit),
        ),
      ],
      children: rejected
          ? [
              if (reason.isNotEmpty)
                WindowNote(
                  icon: Icons.error_outline,
                  title: l10n.scoreProposeRejectedReason(reason),
                  text: l10n.scoreProposeModerator,
                  error: true,
                ),
              WindowField(
                key: const Key('propose-changed'),
                label: l10n.scoreProposeChanged,
                controller: _changed,
                large: true,
                onChanged: (_) => setState(() {}),
              ),
            ]
          : [
              WindowChoices<_License>(
                choices: [
                  for (final l in _License.values)
                    (value: l, label: l.labelIn(l10n), detail: l.code),
                ],
                selected: _license,
                onSelected: _choose,
              ),
            ],
    );
  }
}

/// A small pill showing a contributed score's public-catalog proposal status.
class ScoreProposalTag extends StatelessWidget {
  const ScoreProposalTag({super.key, required this.status});

  /// `pending` / `accepted` / `rejected`.
  final String status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Short labels (the card is small; the long "En attente de vérification" would push
    // the pill too wide) — change: add-score-catalog-proposal.
    final (label, color) = switch (status) {
      'accepted' => (l10n.scoreTagAccepted, CymbraColors.primary),
      'rejected' => (l10n.scoreTagRejected, CymbraColors.error),
      _ => (l10n.scoreTagPending, CymbraColors.onSurfaceVariant),
    };
    // A dark scrim (like the card's other cover overlays) keeps the pill legible over
    // the cover art, with the status colour carried by the text + a subtle border.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
