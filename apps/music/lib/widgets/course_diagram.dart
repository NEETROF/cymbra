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
import '../painters/course_diagram_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';

/// The closed set of built-in diagram ids a course may reference (change:
/// add-notation-courses). Kept in sync with the back-office course editor's
/// diagram picker.
const kCourseDiagramIds = <String>[
  'staff-lines',
  'treble-clef',
  'bass-clef',
  'note-whole',
  'note-half',
  'note-quarter',
  'note-eighth',
];

/// A built-in notation picture, chosen by id among [kCourseDiagramIds]. An
/// unknown one shows a quiet sign rather than failing.
///
/// To be placed on paper. Drawings: `Refonte-lecon-schema-*`.
class CourseDiagram extends StatelessWidget {
  const CourseDiagram({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!kCourseDiagramIds.contains(id)) {
      return Center(
        child: Icon(
          Icons.music_note,
          size: 40,
          color: context.tokens.mutedText,
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.metrics.compact ? Gaps.lg : Gaps.xxl,
      ),
      child: CustomPaint(
        size: Size.infinite,
        painter: CourseDiagramPainter(
          id: id,
          tokens: context.tokens,
          compact: context.metrics.compact,
          spaceName: l10n.lessonSpaceName,
        ),
      ),
    );
  }
}
