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

/// Something that just worked, said at the top of the page it leads to. On a
/// phone it is one line without a box.
///
/// Drawings: `Refonte-connexion-oubli-fait-*`.
class SuccessNotice extends StatelessWidget {
  const SuccessNotice({super.key, required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    if (context.metrics.compact) {
      return Semantics(
        liveRegion: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: Gaps.sm,
          children: [
            Icon(Icons.check_circle, size: 20, color: tokens.success),
            Flexible(
              child: Text(
                '$title $text',
                style: context.type.text(
                  TextSize.s14,
                  weight: FontWeight.w700,
                  color: tokens.success,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      liveRegion: true,
      child: Card(
        color: tokens.raised,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          child: Row(
            spacing: 14,
            children: [
              Icon(Icons.check_circle, size: 26, color: tokens.success),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '$title ', style: emphasis()),
                      TextSpan(text: text),
                    ],
                  ),
                  style: context.type.text(TextSize.s16, height: 23 / 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
