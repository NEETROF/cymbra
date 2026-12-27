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

import '../l10n/gen/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import '../theme/cymbra_tokens.dart';
import 'first_launch_cards.dart';

/// Tells a player that the drums are there. Closes with whether they want to try
/// them.
///
/// Drawings: `Refonte-instrument-propose-*`, without the places, which come
/// later.
class DrumsOfferDialog extends StatelessWidget {
  const DrumsOfferDialog({super.key});

  static const _kit = DrumKitDrawing(paper: Color(0xFFEFE6D4), tom: true);

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Dialog(
      key: const Key('drums-offer'),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: compact ? 640 : 620),
        child: SingleChildScrollView(
          child: compact
              ? ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 236),
                  child: const Stack(
                    children: [
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: 226,
                        child: _kit,
                      ),
                      Padding(
                        padding: EdgeInsets.only(left: 226),
                        child: _Words(),
                      ),
                    ],
                  ),
                )
              : const Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 220, child: _kit),
                    _Words(),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Words extends StatelessWidget {
  const _Words();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    ButtonStyle style(Color background, Color foreground) => cymbraButtonStyle(
      tokens,
      context.metrics,
      size: compact ? ButtonSize.medium : ButtonSize.large,
      background: background,
      foreground: foreground,
    );
    return Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(24, 26, 24, 20)
          : const EdgeInsets.fromLTRB(36, 22, 36, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            l10n.drumsOfferTitle,
            style: context.type.title(compact ? TitleSize.s23 : TitleSize.s34),
          ),
          SizedBox(height: compact ? 6 : 8),
          Text(
            l10n.drumsOfferBody,
            style: context.type.muted(
              compact ? TextSize.s15 : TextSize.s18,
              height: compact ? 1.4 : 1.5,
            ),
          ),
          SizedBox(height: compact ? 62 : 58),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: compact ? Gaps.sm : Gaps.md,
            overflowSpacing: Gaps.sm,
            children: [
              TextButton(
                key: const Key('drums-offer-later'),
                style: style(Colors.transparent, tokens.text),
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l10n.drumsOfferLater),
              ),
              FilledButton(
                key: const Key('drums-offer-try'),
                style: style(tokens.accent, tokens.onAccent),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l10n.drumsOfferTry),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
