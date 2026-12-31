import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/celebration_motion.dart';

void main() {
  const end = 2000.0;

  test('a lesson: its note first, then the one of the next lesson', () {
    const start = StaffMotion(0, LessonMilestone.lesson);
    expect(
      (start.isDone, start.isNextLit, start.plucked),
      (false, false, null),
    );
    const during = StaffMotion(310, LessonMilestone.lesson);
    expect((during.isDone, during.isNextLit), (true, false));
    expect(during.finishedScale, closeTo(1.38, .01));
    expect(during.ripple, isNotNull);
    expect(during.plucked, closeTo(.19, .001));
    const after = StaffMotion(end, LessonMilestone.lesson);
    expect((after.isDone, after.isNextLit), (true, true));
    expect(after.finishedScale, closeTo(1, 1e-9));
    expect(after.nextScale, closeTo(1, 1e-9));
    expect((after.halo, after.ripple, after.plucked), (1, null, null));
    expect((after.lift(3), after.bar), (0, 0));
  });

  test('a unit: the notes hop in turn, then the bar closes', () {
    const during = StaffMotion(590, LessonMilestone.unit);
    expect(during.lift(0), closeTo(1, .01));
    expect(during.lift(1), inExclusiveRange(.5, 1));
    expect(during.lift(6), 0);
    expect((during.bar, during.halo, during.isNextLit), (0, 0, false));
    const after = StaffMotion(end, LessonMilestone.path);
    expect(after.bar, 1);
    for (var i = 0; i < 7; i++) {
      expect(after.lift(i), closeTo(0, 1e-9));
    }
  });

  test('a string is held at both ends, and stops', () {
    double at(double along, double seconds) =>
        stringOffset(along: along, at: .3, seconds: seconds, string: 2).abs();
    expect(at(0, .1), 0);
    expect(at(1, .1), closeTo(0, 1e-9));
    expect(at(.3, 0), greaterThan(.5));
    expect(at(.3, 1.88), lessThan(.02));
  });

  test('the day: the ring closes, then the check lands', () {
    const start = GoalMotion(-300);
    expect((start.filled, start.isClosed, start.checkScale), (0, false, 0));
    const during = GoalMotion(1040);
    expect((during.filled, during.isClosed), (1, true));
    expect(during.ringScale, closeTo(1.3, .01));
    expect(during.ripple, isNotNull);
    const after = GoalMotion(1500);
    expect(after.ringScale, closeTo(1, 1e-9));
    expect(after.checkScale, closeTo(1, 1e-9));
    expect(after.ripple, isNull);
  });
}
