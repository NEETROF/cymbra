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

import '../painters/full_keyboard_painter.dart';
import '../painters/grand_staff_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// The 88 keys of a piano, across the window.
///
/// Drawings: `Refonte-direct-*`.
class FullKeyboard extends StatelessWidget {
  const FullKeyboard({
    super.key,
    this.held = const {},
    this.recent = const {},
    required this.labels,
    required this.semanticLabel,
  });

  final Set<int> held;
  final Set<int> recent;

  /// What is written on each C, by pitch.
  final Map<int, String> labels;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    image: true,
    child: SizedBox(
      height: context.byFormat(phone: 104, tablet: 220, desktop: 190),
      child: CustomPaint(
        size: Size.infinite,
        painter: FullKeyboardPainter(
          held: held,
          recent: recent,
          labels: labels,
          labelStyle: context.type.text(TextSize.s12, weight: FontWeight.w600),
          compact: context.metrics.compact,
        ),
      ),
    ),
  );
}

/// Both staves of the piano, on paper, with the note just played.
///
/// Drawings: `Refonte-direct-*`.
class GrandStaff extends StatelessWidget {
  const GrandStaff({super.key, this.note, required this.semanticLabel});

  /// Its step counted from C0 by white keys, and its alteration.
  final ({int step, int alter})? note;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    image: true,
    child: CustomPaint(
      size: Size.infinite,
      painter: GrandStaffPainter(
        space: context.byFormat(phone: 12, tablet: 25, desktop: 22),
        ink: context.tokens.text,
        noteColor: context.tokens.rightHand,
        note: note,
      ),
    ),
  );
}
