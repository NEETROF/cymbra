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

import '../theme/cymbra_tokens.dart';

/// A microphone inside rings: the app is listening.
///
/// Drawings: `Refonte-micro-ecoute-*`.
class ListeningRings extends StatelessWidget {
  const ListeningRings({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (final (size, alpha) in const [
              (1.0, .08),
              (.78, .12),
              (.56, .18),
              (.34, 1.0),
            ])
              FractionallySizedBox(
                widthFactor: size,
                heightFactor: size,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tokens.accent.withValues(alpha: alpha),
                  ),
                ),
              ),
            FractionallySizedBox(
              widthFactor: .18,
              heightFactor: .18,
              child: FittedBox(child: Icon(Icons.mic, color: tokens.onAccent)),
            ),
          ],
        ),
      ),
    );
  }
}
