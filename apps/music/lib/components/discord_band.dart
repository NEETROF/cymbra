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
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';

/// The invitation to the community on tablet and desktop.
///
/// Drawings: `Refonte-accueil-provisoire-*`.
class DiscordBand extends StatelessWidget {
  const DiscordBand({super.key, required this.height, required this.onJoin});

  final double height;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: height,
      child: Material(
        color: context.tokens.surface,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: DiscordColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.discord,
                  size: 21,
                  color: DiscordColors.foreground,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: l10n.discordTitle,
                        style: context.type.text(
                          TextSize.s16,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const TextSpan(text: '   '),
                      TextSpan(text: l10n.discordText),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.muted(TextSize.s16),
                ),
              ),
              Semantics(
                label: l10n.discordJoinSpoken,
                button: true,
                excludeSemantics: true,
                onTap: onJoin,
                child: TrailingIconButton(
                  label: l10n.discordJoin,
                  icon: Icons.open_in_new,
                  iconSize: 18,
                  padding: 14,
                  onPressed: onJoin,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
