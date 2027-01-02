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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'opening_staff.dart';
import 'round_button.dart';

/// A piece in a narrow list: its first notes, its title, one line, and a button
/// that plays it at once. On larger screens it is a [PieceTile].
///
/// Drawings: `Refonte-etat-lecteur-absent-mobile`.
class PieceRow extends StatelessWidget {
  const PieceRow({
    super.key,
    required this.openingNotes,
    required this.drums,
    required this.title,
    required this.subtitle,
    required this.playLabel,
    required this.onPlay,
    this.timeSignature,
  });

  final String? openingNotes;
  final bool drums;
  final String? timeSignature;
  final String title;
  final String subtitle;

  /// Read aloud for the button.
  final String playLabel;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CymbraMetrics.entry);
    return Material(
      color: context.tokens.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: onPlay,
        borderRadius: radius,
        excludeFromSemantics: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                height: 76,
                child: OpeningStaff(
                  openingNotes: openingNotes,
                  drums: drums,
                  timeSignature: timeSignature,
                  space: 4.7,
                  atMost: 3,
                  radius: 10,
                ),
              ),
              const SizedBox(width: Gaps.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.title(
                        TitleSize.s14,
                        weight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.muted(
                          TextSize.s13,
                          weight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              RoundButton(
                icon: Icons.play_arrow,
                label: playLabel,
                onPressed: onPlay,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
