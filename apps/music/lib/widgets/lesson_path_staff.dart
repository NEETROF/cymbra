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
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/lesson_path_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'lesson_frame.dart' show drawnFormatOf;

/// One lesson of the path.
typedef PathStaffLesson = ({String id, String title, bool done, bool acquired});

/// Lessons that go together on the path.
@immutable
class PathStaffUnit {
  const PathStaffUnit({
    required this.slug,
    required this.title,
    required this.lessons,
  });

  final String slug;
  final String title;
  final List<PathStaffLesson> lessons;

  int get done => lessons.where((lesson) => lesson.done).length;

  /// Nothing is left to do, though some of it was not done.
  bool get isAcquired =>
      done < lessons.length &&
      lessons.every((lesson) => lesson.done || lesson.acquired);
}

/// Sizes of the path in each format.
typedef _Sizes = ({
  double space,
  double step,
  double clef,
  double unitGap,
  double radius,
  double above,
  double toLabels,

  /// Where the next lesson shows when the path opens, from the clef.
  double nextAt,
});

_Sizes _sizesOf(BuildContext context) => switch (drawnFormatOf(context)) {
  DeviceClass.phone => (
    space: 13,
    step: 98,
    clef: 52,
    unitGap: 20,
    radius: 14.5,
    above: 58,
    toLabels: 32,
    nextAt: 329,
  ),
  DeviceClass.tablet => (
    space: 28,
    step: 128,
    clef: 92,
    unitGap: 36,
    radius: 25.8,
    above: 104,
    toLabels: 48,
    nextAt: 612,
  ),
  DeviceClass.desktop => (
    space: 26,
    step: 132,
    clef: 92,
    unitGap: 36,
    radius: 24,
    above: 104,
    toLabels: 48,
    nextAt: 630,
  ),
};

/// Every lesson on one long staff that scrolls behind its clef. It opens on the
/// next lesson, and goes to the following one when that changes.
///
/// Drawings: `Refonte-parcours-*`.
class LessonPathStaff extends StatefulWidget {
  const LessonPathStaff({
    super.key,
    required this.units,
    required this.nextId,
    required this.onOpen,
  });

  final List<PathStaffUnit> units;

  /// Null once every lesson is done.
  final String? nextId;
  final ValueChanged<String> onOpen;

  @override
  State<LessonPathStaff> createState() => _LessonPathStaffState();
}

class _LessonPathStaffState extends State<LessonPathStaff> {
  ScrollController? _scroll;

  @override
  void didUpdateWidget(LessonPathStaff old) {
    super.didUpdateWidget(old);
    final scroll = _scroll;
    if (old.nextId == widget.nextId || scroll == null || !scroll.hasClients) {
      return;
    }
    final next = _offsetOfNext(
      _sizesOf(context),
    ).clamp(0.0, scroll.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(next);
      return;
    }
    scroll.animateTo(
      next,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  /// Left edge of the unit of rank [unit], from the end of the clef.
  double _unitX(_Sizes sizes, int unit) {
    var lessons = 0;
    for (final before in widget.units.take(unit)) {
      lessons += before.lessons.length;
    }
    return lessons * sizes.step + unit * sizes.unitGap;
  }

  double _lessonX(_Sizes sizes, int unit, int lesson) =>
      _unitX(sizes, unit) + (lesson + .5) * sizes.step;

  Iterable<double> _lessonStarts(_Sizes sizes) sync* {
    for (final (u, unit) in widget.units.indexed) {
      for (final l in unit.lessons.indexed) {
        yield _unitX(sizes, u) + l.$1 * sizes.step;
      }
    }
  }

  double _offsetOfNext(_Sizes sizes) {
    for (final (u, unit) in widget.units.indexed) {
      final l = unit.lessons.indexWhere((l) => l.id == widget.nextId);
      if (l >= 0) {
        // Whole lessons only: none is cut by the clef.
        final before = _lessonX(sizes, u, l) - sizes.nextAt;
        return _lessonStarts(sizes).firstWhere((x) => x >= before - 1);
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = _sizesOf(context);
    final tokens = context.tokens;
    final scroll = _scroll ??= ScrollController(
      initialScrollOffset: _offsetOfNext(sizes),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final staff = 4 * sizes.space;
        final larger = MediaQuery.textScalerOf(context).scale(10) / 10;
        final names = (context.metrics.compact ? 48.0 : 60.0) * larger;
        final block = sizes.above * larger + staff + sizes.toLabels + names;
        // A little above the middle, as the page reads from the top.
        final top =
            math.max(0.0, constraints.maxHeight - block) * .2 +
            sizes.above * larger;
        final width = _unitX(sizes, widget.units.length) + sizes.step / 2;
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: LessonPathPainter(
                  tokens: tokens,
                  notes: const [],
                  top: top,
                  space: sizes.space,
                  radius: sizes.radius,
                  staff: true,
                  clef: tokens.text,
                ),
              ),
            ),
            Positioned.fill(
              left: sizes.clef,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  scrollbars: false,
                  // A mouse can drag the staff too.
                  dragDevices: PointerDeviceKind.values.toSet(),
                ),
                child: SingleChildScrollView(
                  key: const Key('path-staff'),
                  controller: scroll,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: math.max(width, constraints.maxWidth - sizes.clef),
                    height: constraints.maxHeight,
                    child: _track(sizes, scroll, top, names),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _track(
    _Sizes sizes,
    ScrollController scroll,
    double top,
    double names,
  ) {
    final units = widget.units;
    LessonStage stageOf(PathStaffLesson lesson) => lesson.done
        ? LessonStage.done
        : lesson.id == widget.nextId
        ? LessonStage.next
        : lesson.acquired
        ? LessonStage.acquired
        : LessonStage.later;
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: LessonPathPainter(
              tokens: context.tokens,
              top: top,
              space: sizes.space,
              radius: sizes.radius,
              bars: [
                for (var u = 1; u < units.length; u++)
                  _unitX(sizes, u) - sizes.unitGap * .22,
              ],
              notes: [
                for (final (u, unit) in units.indexed)
                  for (final (l, lesson) in unit.lessons.indexed)
                    LessonNote(
                      x: _lessonX(sizes, u, l),
                      line: lessonLine(unit: u, lesson: l),
                      stage: stageOf(lesson),
                      halo: lesson.id == widget.nextId,
                    ),
              ],
            ),
          ),
        ),
        for (final (u, unit) in units.indexed)
          for (final (l, lesson) in unit.lessons.indexed)
            Positioned(
              left: _lessonX(sizes, u, l) - sizes.step / 2,
              width: sizes.step,
              top: top - sizes.space * 1.5,
              height: sizes.space * 5.5 + sizes.toLabels + names,
              child: _LessonButton(
                key: Key('path-node-${lesson.id}'),
                title: lesson.title,
                stage: stageOf(lesson),
                height: names,
                onPressed: () => widget.onOpen(lesson.id),
              ),
            ),
        for (final (u, unit) in units.indexed)
          _UnitTitle(
            key: Key('path-unit-${unit.slug}'),
            unit: unit,
            scroll: scroll,
            left: _unitX(sizes, u),
            width: unit.lessons.length * sizes.step,
            bottom: top - (context.metrics.compact ? 14 : 40),
          ),
      ],
    );
  }
}

/// A note and its name: one area to touch.
class _LessonButton extends StatelessWidget {
  const _LessonButton({
    super.key,
    required this.title,
    required this.stage,
    required this.height,
    required this.onPressed,
  });

  final String title;
  final LessonStage stage;
  final double height;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final next = stage == LessonStage.next;
    return Semantics(
      button: true,
      selected: next,
      label: switch (stage) {
        LessonStage.done => '$title, ${l10n.pathUnitDone}',
        LessonStage.acquired => '$title, ${l10n.pathAcquired}',
        _ => title,
      },
      excludeSemantics: true,
      onTap: onPressed,
      child: InkWell(
        onTap: onPressed,
        customBorder: Theme.of(context).cardTheme.shape,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gaps.xs),
              child: Text(
                title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.type.text(
                  context.metrics.compact ? TextSize.s12 : TextSize.s15,
                  weight: next ? FontWeight.w700 : FontWeight.w500,
                  height: 1.3,
                  color: switch (stage) {
                    LessonStage.done || LessonStage.acquired => tokens.text,
                    LessonStage.next => tokens.accent,
                    LessonStage.later => tokens.mutedText,
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The name of a unit above its notes. It stays in view while the unit scrolls,
/// as long as there is room for it.
class _UnitTitle extends StatelessWidget {
  const _UnitTitle({
    super.key,
    required this.unit,
    required this.scroll,
    required this.left,
    required this.width,
    required this.bottom,
  });

  final PathStaffUnit unit;
  final ScrollController scroll;
  final double left;
  final double width;

  /// Height of the lower edge.
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final done = unit.done;
    final total = unit.lessons.length;
    final all = done == total;
    return ListenableBuilder(
      listenable: scroll,
      builder: (context, child) {
        final offset = scroll.hasClients
            ? scroll.offset
            : scroll.initialScrollOffset;
        final kept = math.min(width, compact ? 190.0 : 300.0);
        final moved = (offset - left).clamp(0.0, width);
        // Too little room is left for a name: the note names are enough.
        if (width - moved < kept) return const SizedBox.shrink();
        return Positioned(
          left: left + moved,
          width: width - moved,
          top: 0,
          height: bottom,
          child: child!,
        );
      },
      child: Padding(
        padding: EdgeInsets.only(left: compact ? 4 : 8, right: Gaps.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              unit.title.isEmpty ? unit.slug : unit.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.title(
                compact ? TitleSize.s14 : TitleSize.s20,
                weight: FontWeight.w700,
              ),
            ),
            Text(
              all
                  ? l10n.pathUnitDone
                  : unit.isAcquired
                  ? l10n.pathAcquired
                  : l10n.pathUnitProgress(done, total),
              style: context.type.text(
                compact ? TextSize.s12 : TextSize.s14,
                weight: FontWeight.w600,
                color: all || unit.isAcquired
                    ? context.tokens.success
                    : context.tokens.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
