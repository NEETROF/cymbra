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

/// Stands in for the app's file: the summary a finished run ends on, as the
/// prototype has it — the piece, the score in the colour of its tier, and
/// *Retry*. The app's also breaks the score down, shows the standing on the
/// piece's leaderboard, asks for a rating and offers to replay the mistakes.
library;

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/session_summary.dart';
import '../theme/cymbra_theme.dart';
import '../theme/scoring_style.dart';

enum SummaryAction { replay, retry, close }

Future<SummaryAction> showSessionSummary(
  BuildContext context,
  SessionResult result,
) async {
  final action = await showDialog<SummaryAction>(
    context: context,
    barrierDismissible: false,
    builder: (context) =>
        PopScope(canPop: false, child: _SummaryDialog(result: result)),
  );
  return action ?? SummaryAction.close;
}

class _SummaryDialog extends StatelessWidget {
  const _SummaryDialog({required this.result});

  final SessionResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accent = (result.overallSyncPct ~/ 20).tierColor;

    return Dialog(
      backgroundColor: CymbraColors.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, color: CymbraColors.onSurface),
                  onPressed: () =>
                      Navigator.of(context).pop(SummaryAction.close),
                ),
              ),
              Text(
                '${result.title} · ${l10n.summaryHands(result.hands)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: CymbraColors.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              Text(
                '${result.overallSyncPct.round()}%',
                key: const Key('summary-score'),
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w500,
                  color: accent,
                  height: 1.2,
                ),
              ),
              Text(
                l10n.summaryOverall,
                style: const TextStyle(
                  fontSize: 12,
                  color: CymbraColors.outline,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () =>
                      Navigator.of(context).pop(SummaryAction.retry),
                  child: Text(
                    l10n.summaryRetry,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
