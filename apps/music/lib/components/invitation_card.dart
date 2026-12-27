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

/// A card in the accent colour that offers something, never a refusal.
///
/// Drawings: `Refonte-reglages-app-sans-compte-*`.
class InvitationCard extends StatelessWidget {
  const InvitationCard({
    super.key,
    required this.title,
    required this.text,
    required this.action,
  });

  /// Left out on a phone, for lack of height.
  final String title;
  final String text;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Card(
      color: context.tokens.accentSoft,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 16 : 28,
          vertical: 20,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 48 : 60),
          child: Row(
            spacing: compact ? 14 : Gaps.xxl,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 5,
                  children: [
                    if (!compact)
                      Text(title, style: context.type.title(TitleSize.s22)),
                    Text(
                      text,
                      style: context.type.text(
                        compact ? TextSize.s14 : TextSize.s16,
                        weight: compact ? FontWeight.w600 : FontWeight.w400,
                        height: compact ? 1.5 : 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: compact ? 158 : 184),
                child: action,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
