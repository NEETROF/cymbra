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
import '../components/message_dialog.dart' show showCymbraDialog;
import '../l10n/gen/app_localizations.dart';
import '../state/notation_data.dart';
import '../theme/redesign_theme.dart';

/// Why a piece cannot be opened, when the player can only turn to another.
enum ScoreRefusal {
  /// Removed from the catalogue.
  gone,

  /// Too many pieces opened in a short time.
  pause;

  static ScoreRefusal? of(ScoreLoadFailure failure) => switch (failure) {
    ScoreLoadFailure.notFound => gone,
    ScoreLoadFailure.rateLimited => pause,
    _ => null,
  };
}

/// Says why the piece did not open. [onBrowse] takes the player to other pieces;
/// without it, the window can only be closed.
///
/// Drawings: `Refonte-morceau-retire-*`, `Refonte-trop-ouvertures-*`.
Future<void> showScoreRefusal(
  BuildContext context,
  ScoreLoadFailure failure, {
  void Function({required bool mine})? onBrowse,
}) {
  final l10n = AppLocalizations.of(context);
  final gone = ScoreRefusal.of(failure) == ScoreRefusal.gone;
  return showCymbraDialog<void>(
    context,
    // ignore: repeated_structure, FormWindow is the shared part
    builder: (dialog) => RedesignTheme(
      child: FormWindow(
        title: gone ? l10n.scoreGoneTitle : l10n.scorePauseTitle,
        text: gone ? l10n.scoreGoneText : l10n.scorePauseText,
        width: 620,
        phoneWidth: gone ? 560 : 580,
        closable: false,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(MaterialLocalizations.of(dialog).closeButtonLabel),
          ),
          if (onBrowse != null)
            FilledButton(
              onPressed: () {
                Navigator.of(dialog).pop();
                onBrowse(mine: !gone);
              },
              child: Text(gone ? l10n.scoreGoneChoose : l10n.scorePauseMine),
            ),
        ],
      ),
    ),
  );
}
