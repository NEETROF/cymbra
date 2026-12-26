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

import '../src/rust/api/musicxml.dart';

/// Tempo of a score that carries none.
const int kDefaultBpm = 90;

/// A stretch of the played music at one tempo, from [startMs] /
/// [startQuarters] (both counted from the start of the piece) to the next one.
class TempoSegment {
  final double startMs;
  final double startQuarters;

  /// Quarter notes per minute.
  final double quarterBpm;

  const TempoSegment({
    required this.startMs,
    required this.startQuarters,
    required this.quarterBpm,
  });
}

/// How the played piece runs in time: its tempos, the musical length of its bars
/// and the instant of every beat. Whatever needs a beat or a place in a bar reads
/// it here — dividing a bar's duration is wrong as soon as the tempo changes
/// inside it.
///
/// Empty ([none]) for the demo and the courses, which have no parsed score and
/// keep a steady beat.
class TempoTimeline {
  /// The tempos met while playing, in order (repeats unrolled).
  final List<TempoSegment> segments;

  /// Where each played bar starts, in quarter notes, then where the last ends.
  final List<double> barQuarters;

  /// Time (ms) of each written beat of each played bar. The first of a bar is
  /// the bar's own (rounded) start, so a run started there hears its downbeat.
  final List<List<double>> beatsMs;

  const TempoTimeline({
    required this.segments,
    required this.barQuarters,
    required this.beatsMs,
  });

  static const none = TempoTimeline(segments: [], barQuarters: [], beatsMs: []);

  /// The score's tempo at [ms], or null when there is no score. A segment counts
  /// from its rounded start, like the notes and bars a seek lands on.
  double? bpmAt(double ms) {
    if (segments.isEmpty) return null;
    return segments
        .lastWhere((s) => s.startMs.round() <= ms, orElse: () => segments.first)
        .quarterBpm;
  }

  /// How far into played bar [bar] the music is at [ms], from 0 to 1 — as
  /// written, not as elapsed. Null when the bar is unknown.
  double? fractionIn(int bar, double ms) {
    if (bar < 0 || bar + 1 >= barQuarters.length) return null;
    final length = barQuarters[bar + 1] - barQuarters[bar];
    if (length <= 0) return 0;
    final s = segments.lastWhere(
      (s) => s.startMs <= ms,
      orElse: () => segments.first,
    );
    final quarters = s.startQuarters + (ms - s.startMs) * s.quarterBpm / 60000;
    return ((quarters - barQuarters[bar]) / length).clamp(0.0, 1.0);
  }
}

typedef _Segment = ({int startDiv, double startMs, double quarterMs});

/// Turns positions of the played music (absolute divisions, repeats unrolled)
/// into time, by integrating the score's tempo map bar after bar.
///
/// Mirrors `Timeline` in `crates/musicxml-core/src/tempo.rs`, operation for
/// operation; the fixtures of `testdata/tempo` hold the two together. The rules
/// (which mark counts, in which unit) are the engine's: [ScoreDocument.tempoMap]
/// arrives resolved.
class TempoTimelineBuilder {
  TempoTimelineBuilder(ScoreDocument document)
    : _map = document.tempoMap,
      _divisions = document.attributes.divisions < 1
          ? 1
          : document.attributes.divisions;

  final List<TempoChange> _map;
  final int _divisions;
  final _segments = <_Segment>[];
  final _barStarts = <int>[];
  final _beatsMs = <List<double>>[];
  var _endDiv = 0;

  /// Appends the played bar [writtenIndex], [span] divisions long, starting at
  /// [startDiv]. Its tempo depends on where it is written, not on the pass.
  void pushMeasure(
    int writtenIndex,
    TimeSignature time, {
    required int startDiv,
    required int span,
  }) {
    // The last tempo written at or before the barline; the score's first one
    // for the music that precedes any mark.
    final inside = _map.indexWhere(
      (t) =>
          t.measureIndex > writtenIndex ||
          (t.measureIndex == writtenIndex && t.positionDivisions > 0),
    );
    final next = inside < 0 ? _map.length : inside;
    final inForce = next == 0 ? 0 : next - 1;
    _push(
      startDiv,
      _map.isEmpty ? kDefaultBpm.toDouble() : _map[inForce].quarterBpm,
    );
    for (var i = next; i < _map.length; i++) {
      final t = _map[i];
      if (t.measureIndex != writtenIndex || t.positionDivisions >= span) break;
      _push(startDiv + t.positionDivisions, t.quarterBpm);
    }

    _barStarts.add(startDiv);
    _endDiv = startDiv + span;
    final beat = _divisions * 4 / (time.beatType == 0 ? 4 : time.beatType);
    _beatsMs.add([
      for (var b = 0; b * beat < span; b++)
        b == 0 ? at(startDiv).roundToDouble() : at(startDiv + b * beat),
    ]);
  }

  void _push(int startDiv, double bpm) {
    final quarterMs = 60000.0 / bpm;
    if (_segments.isNotEmpty && _segments.last.quarterMs == quarterMs) return;
    _segments.add((
      startDiv: startDiv,
      startMs: _segments.isEmpty ? 0 : at(startDiv),
      quarterMs: quarterMs,
    ));
  }

  /// Index of the segment in force at [div] — searched from the end, where the
  /// bar being derived is.
  int _segmentAt(num div) {
    var i = _segments.length - 1;
    while (i > 0 && _segments[i].startDiv > div) {
      i--;
    }
    return i;
  }

  /// Time (ms) of absolute position [div].
  double at(num div) {
    final s = _segments[_segmentAt(div)];
    return s.startMs + (div - s.startDiv) * (s.quarterMs / _divisions);
  }

  /// Time (ms) between two positions, across every tempo in between.
  double between(int from, int to) {
    final i = _segmentAt(from);
    if (i + 1 < _segments.length && _segments[i + 1].startDiv < to) {
      return at(to) - at(from);
    }
    return (to - from) * (_segments[i].quarterMs / _divisions);
  }

  /// Length (ms) of a quarter note at [div].
  double quarterMsAt(int div) => _segments[_segmentAt(div)].quarterMs;

  TempoTimeline build() => TempoTimeline(
    segments: [
      for (final s in _segments)
        TempoSegment(
          startMs: s.startMs,
          startQuarters: s.startDiv / _divisions,
          quarterBpm: 60000.0 / s.quarterMs,
        ),
    ],
    barQuarters: [
      for (final d in [..._barStarts, _endDiv]) d / _divisions,
    ],
    beatsMs: _beatsMs,
  );
}
