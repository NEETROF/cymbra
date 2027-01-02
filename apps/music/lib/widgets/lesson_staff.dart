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

import '../courses/course_manifest.dart' show LessonStaffElement, LessonTimeSig;
import '../courses/lesson_pitch.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/lesson_staff_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'lesson_frame.dart' show drawnFormatOf, lessonNoteName;

/// What an exercise says about one note of the staff.
enum StaffMark {
  /// The note to play now, among others.
  current,

  /// Found.
  right,
}

/// How large a lesson staff may get.
enum LessonStaffScale {
  /// One question above the keyboard or the answers.
  exercise(desktop: 28, tablet: 32, phone: 14, width: 700, phoneWidth: 400),

  /// A few notes in a row, in the placement test.
  row(desktop: 28, tablet: 28, phone: 13, width: 764, phoneWidth: 434),

  /// A picture to look at.
  picture(desktop: 34, tablet: 34, phone: 19, width: 1080, phoneWidth: 620),

  /// Large enough to aim at a line.
  placing(desktop: 42, tablet: 42, phone: 19, width: 900, phoneWidth: 560),

  /// The start of a lesson, beside its title.
  excerpt(desktop: 18, tablet: 18, phone: 11, width: 520, phoneWidth: 360),

  /// The notes alone, from side to side, on the paper of today's session.
  session(
    desktop: 16,
    tablet: 16,
    phone: 9.5,
    width: 300,
    phoneWidth: 180,
    bare: true,
  );

  const LessonStaffScale({
    required this.desktop,
    required this.tablet,
    required this.phone,
    required this.width,
    required this.phoneWidth,
    this.bare = false,
  });

  final double desktop;
  final double tablet;
  final double phone;
  final double width;
  final double phoneWidth;

  /// Without margins, nor anything written under the notes.
  final bool bare;
}

/// The staff every lesson draws on: a clef, a key and a time signature, and
/// hand-written [elements]. It fills its box, up to the size of its [scale].
///
/// To be placed on paper. With [onTapStep], touching a line or a space tells
/// which one.
///
/// Drawings: `Refonte-lecon-portee-*`, `Refonte-lecon-jouer-*`,
/// `Refonte-lecon-placer-*`.
class LessonStaff extends StatelessWidget {
  const LessonStaff({
    super.key,
    required this.clef,
    this.keyFifths = 0,
    this.time,
    this.elements = const [],
    this.marks = const {},
    this.labels = false,
    this.stacked = false,
    this.places,
    this.ghost,
    this.onTapStep,
    this.scale = LessonStaffScale.exercise,
    this.onBeats = false,
  });

  final LessonClef clef;
  final int keyFifths;
  final LessonTimeSig? time;
  final List<LessonStaffElement> elements;

  /// By rank of the element. The others take the colour of their hand.
  final Map<int, StaffMark> marks;

  /// Writes the name of each note under it.
  final bool labels;

  /// Draws every note at the same place: a chord.
  final bool stacked;

  /// Number of places kept, for notes that come one by one.
  final int? places;

  /// A note put in the wrong place, drawn after the others.
  final LessonPitch? ghost;

  /// Called with the line or space touched, in half spaces from the lowest
  /// line.
  final ValueChanged<int>? onTapStep;
  final LessonStaffScale scale;

  /// Gives each note the width it lasts, over every beat of the bar.
  final bool onBeats;

  /// First beat and length of each element, or null when one of them does not
  /// fall on a beat.
  List<({int first, int length})>? get _beats {
    final time = this.time;
    if (time == null || stacked) return null;
    final beats = <({int first, int length})>[];
    var at = 0;
    for (final element in elements) {
      final length = element.fig.beats(time.beatType);
      if (length < 1 || length != length.roundToDouble()) return null;
      beats.add((first: at, length: length.round()));
      at += length.round();
    }
    return beats;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _staff(context, constraints),
  );

  Widget _staff(BuildContext context, BoxConstraints constraints) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final beats = _beats;
    final spread = onBeats && beats != null && beats.isNotEmpty;
    final slots = spread
        ? _slotsOver(beats)
        : places ?? (stacked ? 1 : elements.length);
    final names = scale.bare
        ? const <StaffName>[]
        : spread
        ? _namesOver(context, beats, slots)
        : _namesUnder(context, beats);
    final size = Size(
      math.min(
        constraints.maxWidth -
            (scale.bare
                ? 0
                : compact
                ? 28
                : 56),
        compact ? scale.phoneWidth : scale.width,
      ),
      constraints.maxHeight,
    );
    final geometry = LessonStaffGeometry.fit(
      size: size,
      maxSpace: switch (drawnFormatOf(context)) {
        DeviceClass.phone => scale.phone,
        DeviceClass.tablet => scale.tablet,
        DeviceClass.desktop => scale.desktop,
      },
      clef: clef,
      slots: math.max(1, slots),
      keyFifths: keyFifths,
      time: time != null,
      names: names.isNotEmpty,
      barline: spread,
      pitches: [for (final element in elements) ?element.pitch, ?ghost],
      tappable: this.onTapStep != null,
    );
    final paint = CustomPaint(
      size: size,
      painter: LessonStaffPainter(
        tokens: tokens,
        geometry: geometry,
        clef: clef,
        keyFifths: keyFifths,
        time: time,
        elements: elements,
        slots: [
          if (spread)
            for (final beat in beats) beat.first.toDouble(),
        ],
        colors: {
          for (final MapEntry(:key, :value) in marks.entries)
            key: switch (value) {
              StaffMark.current => tokens.accent,
              StaffMark.right => tokens.success,
            },
        },
        names: names,
        stacked: stacked,
        barline: spread,
        ghost: ghost,
        ghostSlot: elements.length.toDouble(),
      ),
    );
    final onTapStep = this.onTapStep;
    return Center(
      child: onTapStep == null
          ? paint
          : GestureDetector(
              key: const Key('lesson-staff-tap'),
              behavior: HitTestBehavior.opaque,
              // Where it is touched matters: nothing to read aloud.
              excludeFromSemantics: true,
              onTapDown: (d) => onTapStep(geometry.stepAt(d.localPosition.dy)),
              child: paint,
            ),
    );
  }

  int get _bar => time?.beats ?? 1;

  /// Whole bars, for the [beats] to fall in.
  int _slotsOver(List<({int first, int length})> beats) {
    final total = beats.last.first + beats.last.length;
    return math.max(_bar, (total / _bar).ceil() * _bar);
  }

  /// Under a staff that shows every beat: the names, or the count.
  List<StaffName> _namesOver(
    BuildContext context,
    List<({int first, int length})> beats,
    int slots,
  ) => labels
      ? _noteNames(context, (i) => beats[i].first)
      : [
          for (var beat = 0; beat < slots; beat++)
            (slot: beat.toDouble(), text: '${beat % _bar + 1}', color: null),
        ];

  /// Under a staff with one place for each note: the names, or the beats each
  /// one lasts.
  List<StaffName> _namesUnder(
    BuildContext context,
    List<({int first, int length})>? beats,
  ) {
    if (labels) return _noteNames(context, (i) => i);
    final l10n = AppLocalizations.of(context);
    return [
      for (final (i, beat) in (beats ?? const []).indexed)
        (
          slot: i.toDouble(),
          text: _count(l10n, beat.first % _bar + 1, beat.length),
          color: null,
        ),
    ];
  }

  List<StaffName> _noteNames(
    BuildContext context,
    int Function(int element) slotOf,
  ) => [
    for (final (i, element) in elements.indexed)
      if (element.pitch case final pitch? when !element.fig.rest)
        (
          slot: slotOf(i).toDouble(),
          text: lessonNoteName(context, pitch.name),
          color: marks[i] == StaffMark.right ? context.tokens.success : null,
        ),
  ];

  String _count(AppLocalizations l10n, int first, int length) {
    if (length == 1) return '$first';
    final several = length == 2 ? 'two' : 'more';
    return l10n.lessonBeats(several, first, first + length - 1);
  }
}
