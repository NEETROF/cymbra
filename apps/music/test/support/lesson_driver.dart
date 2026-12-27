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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/lesson_keyboard_painter.dart';
import 'package:music/painters/lesson_staff_painter.dart';
import 'package:music/painters/piano_layout.dart';

/// Goes through a lesson the way a player does.
class LessonDriver {
  const LessonDriver(this.tester);

  final WidgetTester tester;

  /// Leaves [steps] steps behind: "next", or "skip" once it is offered.
  Future<void> pass(int steps) async {
    for (var i = 0; i < steps; i++) {
      final next = find.byKey(const Key('lesson-next'));
      if (next.evaluate().isEmpty) {
        await tester.pump(const Duration(seconds: 13));
        await tester.pump();
        await tester.tap(find.byKey(const Key('lesson-skip')));
      } else {
        await tester.tap(next);
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  LessonKeyboardPainter keyboard(String key) =>
      tester.widget<CustomPaint>(find.byKey(Key(key))).painter!
          as LessonKeyboardPainter;

  /// Presses the key of [pitch] on the keyboard named [key].
  Future<void> press(String key, int pitch) async {
    final rect = tester.getRect(find.byKey(Key(key)));
    await tester.tapAt(
      rect.topLeft +
          Offset(
            keyboard(key).layout.centerX(pitch),
            rect.height * (PianoLayout.isBlack(pitch) ? .3 : .9),
          ),
    );
    await tester.pump();
  }

  LessonStaffPainter get staff =>
      tester
              .widget<CustomPaint>(
                find.byWidgetPredicate(
                  (w) => w is CustomPaint && w.painter is LessonStaffPainter,
                ),
              )
              .painter!
          as LessonStaffPainter;

  /// Touches the staff at [step] half spaces over its lowest line.
  Future<void> touchStaff(int step) async {
    final box = tester.getRect(find.byKey(const Key('lesson-staff-tap')));
    final geometry = staff.geometry;
    await tester.tapAt(
      Offset(
        box.center.dx,
        box.top + geometry.bottom - step * geometry.space / 2,
      ),
    );
    await tester.pump();
  }
}
