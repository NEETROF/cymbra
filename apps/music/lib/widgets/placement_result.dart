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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../courses/course_manifest.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/lesson_path_painter.dart';
import '../state/path_placement.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'lesson_celebration.dart';
import 'lesson_frame.dart';

/// Where the test makes the player start: the units of the path as notes, and the
/// lesson found one touch away.
///
/// Drawings: `Refonte-test-resultat-*`, `Refonte-test-debut-*`.
class PlacementResult extends StatelessWidget {
  const PlacementResult({
    super.key,
    required this.run,
    required this.before,
    required this.onPath,
    required this.onStart,
  });

  /// A test that is over.
  final PlacementRun run;

  /// Lessons before the one found.
  final int before;
  final VoidCallback onPath;
  final ValueChanged<CourseListing> onStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final found = run.found!;
    final lesson = run.starts[found];
    final title = resolveInline(
      lesson.title,
      Localizations.localeOf(context).languageCode,
    );
    final fromTheStart = found == 0;
    return LessonEnding(
      picture: _UnitsStaff(found: found, units: run.starts.length),
      title: fromTheStart
          ? l10n.placementFirstTitle
          : l10n.placementFoundTitle(lesson.unit, title),
      titleSize: compact ? TitleSize.s34 : TitleSize.s68,
      text: fromTheStart
          ? l10n.placementFirstText
          : l10n.placementFoundText(before),
      air: switch (drawnFormatOf(context)) {
        DeviceClass.phone => (text: 4, actions: 54, bottom: 26),
        DeviceClass.tablet => (text: 8, actions: 118, bottom: 94),
        DeviceClass.desktop => (text: 8, actions: 105, bottom: 74),
      },
      close: (label: l10n.placementSeePath, width: compact ? 170 : 230),
      onClose: onPath,
      next: (
        label: fromTheStart
            ? l10n.placementStartFirst
            : l10n.placementStartAt(title),
        width: compact ? 300 : 430,
      ),
      onNext: () => onStart(lesson),
    );
  }
}

/// The units of the path as the notes of a scale, those before [found] acquired.
class _UnitsStaff extends StatelessWidget {
  const _UnitsStaff({required this.found, required this.units});

  final int found;
  final int units;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final space = math.min(compact ? 14.0 : 28.0, size.height / 8);
        final margin = compact ? 24.0 : 38.0;
        final first = compact ? 114.0 : 218.0;
        final step = (size.width - (compact ? 138 : 276)) / units;
        return CustomPaint(
          size: size,
          painter: LessonPathPainter(
            tokens: tokens,
            top: size.height / 2 - 2 * space,
            space: space,
            radius: space * .9,
            stem: space * 2.95,
            staff: true,
            margin: margin,
            clef: tokens.text,
            clefLeft: margin + 4,
            emptyHead: tokens.paper,
            notes: [
              for (var unit = 0; unit < units; unit++)
                LessonNote(
                  x: first + (unit + .5) * step,
                  line: 8 - unit,
                  stage: unit < found
                      ? LessonStage.acquired
                      : unit == found
                      ? LessonStage.next
                      : LessonStage.later,
                  halo: unit == found,
                ),
            ],
          ),
        );
      },
    );
  }
}
