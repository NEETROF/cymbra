import 'package:flutter_test/flutter_test.dart';
import 'package:music/state/player_data.dart';

void main() {
  final data = PlayerData(
    notes: [
      for (var i = 0; i < 8; i++)
        TimedNote(
          pitch: 60 + i,
          startMs: i * 500,
          durationMs: 500,
          staff: 1 + i % 2,
        ),
    ],
    songEndMs: 4000,
    measureStartMs: [0, 2000],
    writtenMeasureOf: [0, 1],
    writtenMeasureCount: 2,
  );

  test('while the piece runs, the same lists are given at every frame', () {
    final next = data.copyWith(elapsedMs: 16);
    expect(next.notes, same(data.notes));
    expect(next.visibleNotes, same(data.visibleNotes));
    expect(next.visibleRests, same(data.visibleRests));
    expect(next.visibleTieContinuations, same(data.visibleTieContinuations));
  });

  test('another hand or passage gives other notes, and back', () {
    List<int> shown(PlayerData d) => [for (final n in d.visibleNotes) n.pitch];
    expect(shown(data), hasLength(8));
    expect(shown(data.copyWith(selectedHands: Hand.right)), [60, 62, 64, 66]);
    expect(shown(data.copyWith(selectedHands: Hand.left)), [61, 63, 65, 67]);
    expect(
      shown(data.copyWith(practiceStartMeasure: 1, practiceEndMeasure: 1)),
      [64, 65, 66, 67],
    );
    expect(shown(data), hasLength(8));
  });
}
