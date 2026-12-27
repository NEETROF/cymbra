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

import '../state/note_ornament.dart';
import 'music_signs.dart';

/// One sound of the example of a sign: a note, a stroke, or a beat of the
/// count when [pitch] is null.
typedef SignSound = ({int atMs, int ms, int? pitch, int velocity, bool accent});

/// One beat of the examples: 100 a minute.
const int kSignBeatMs = 600;

const _loud = 112;
const _medium = 84;
const _soft = 48;

/// The example of [sign], in order of time. On the drums a rhythm is played on
/// the snare.
List<SignSound> signSounds(MusicSign sign, {required bool percussion}) {
  final example = _Example(percussion: percussion);
  _write(sign, example, percussion: percussion);
  return example.sounds..sort((a, b) => a.atMs.compareTo(b.atMs));
}

/// The notes of [ornament] as they are played: a trill goes on, the others end
/// on the written note, held.
List<SignSound> ornamentSounds(NoteOrnament ornament) {
  final keys = ornament.played;
  final trill = ornament.kind == OrnamentKind.trill;
  final count = trill ? 14 : keys.length;
  const quick = 95;
  return [
    for (var i = 0; i < count; i++)
      (
        atMs: i * quick,
        ms: i == count - 1 ? (trill ? 300 : 900) : quick - 8,
        pitch: keys[i % keys.length].pitch,
        velocity: _medium,
        accent: false,
      ),
  ];
}

class _Example {
  _Example({required this.percussion});

  final bool percussion;
  final sounds = <SignSound>[];

  /// Where the next note starts, in beats.
  double at = 0;

  /// A note of [beats], heard for [held] of them.
  void note(
    int pitch, [
    double beats = 1,
    int velocity = _medium,
    double held = .92,
  ]) {
    with_(pitch, beats, velocity, held);
    at += beats;
  }

  /// A note that starts with the next one.
  void with_(
    int pitch, [
    double beats = 1,
    int velocity = _medium,
    double held = .92,
  ]) => sounds.add((
    atMs: (at * kSignBeatMs).round(),
    ms: (beats * held * kSignBeatMs).round(),
    pitch: pitch,
    velocity: velocity,
    accent: false,
  ));

  void rest([double beats = 1]) => at += beats;

  /// The beats counted aloud under everything written so far. [per] of them
  /// make a measure.
  void count({int per = 4}) {
    for (var beat = 0; beat < at.ceil(); beat++) {
      sounds.add((
        atMs: beat * kSignBeatMs,
        ms: 0,
        pitch: null,
        velocity: 0,
        accent: beat % per == 0,
      ));
    }
  }

  /// The melody the repeats walk through: a measure of two notes.
  void measure(int number, [int velocity = _medium]) {
    final (first, second) = percussion
        ? const [(36, 38), (36, 42), (45, 41)][number]
        : const [(60, 64), (65, 67), (72, 72)][number];
    note(first, 1, velocity);
    note(second, 1, velocity);
  }
}

void _write(MusicSign sign, _Example e, {required bool percussion}) {
  final a = percussion ? 38 : 69;

  void measures(List<int> numbers) => numbers.forEach(e.measure);
  void around(double silence) => e
    ..note(a)
    ..rest(silence)
    ..note(a)
    ..count();

  /// The same note in the ordinary strength, then in that of the sign.
  void compared(int velocity) => e
    ..note(a, 1, _medium)
    ..rest()
    ..note(a, 1, velocity);

  switch (sign) {
    case MusicSign.whole:
      e
        ..note(a, 4)
        ..count();
    case MusicSign.half:
      e
        ..note(a, 2)
        ..note(a, 2)
        ..count();
    case MusicSign.quarter:
      for (var i = 0; i < 4; i++) {
        e.note(a);
      }
      e.count();
    case MusicSign.eighth || MusicSign.beamed:
      for (var i = 0; i < 8; i++) {
        e.note(a, .5);
      }
      e.count();
    case MusicSign.dotted || MusicSign.dot:
      e
        ..note(a, 1.5)
        ..note(a, .5)
        ..note(a, 2)
        ..count();
    case MusicSign.triplet:
      for (var i = 0; i < 6; i++) {
        e.note(a, 1 / 3);
      }
      e
        ..note(a, 2)
        ..count();
    case MusicSign.grace:
      e
        ..note(71, .1)
        ..note(a, 1.9);
    case MusicSign.trill ||
        MusicSign.mordent ||
        MusicSign.lowerMordent ||
        MusicSign.turn:
      e.sounds.addAll(ornamentSounds(sign.ornament!));
    case MusicSign.sharp:
      e
        ..note(65)
        ..note(66, 2);
    case MusicSign.flat:
      e
        ..note(67)
        ..note(66, 2);
    case MusicSign.natural:
      e
        ..note(66)
        ..note(65, 2);
    case MusicSign.keySignature:
      for (final pitch in const [62, 64, 66, 67, 69, 71, 73, 74]) {
        e.note(pitch, .5);
      }
    case MusicSign.restWhole:
      around(4);
    case MusicSign.restHalf:
      around(2);
    case MusicSign.restQuarter:
      around(1);
    case MusicSign.restEighth:
      e
        ..note(a, .5)
        ..rest(.5)
        ..note(a, .5)
        ..rest(.5)
        ..note(a)
        ..count();
    case MusicSign.hiHatOpen:
      e
        ..note(42)
        ..note(46, 2);
    case MusicSign.kick ||
        MusicSign.snare ||
        MusicSign.hiHat ||
        MusicSign.crash ||
        MusicSign.tomHigh ||
        MusicSign.tomHiMid ||
        MusicSign.tomLow ||
        MusicSign.tomFloor:
      e
        ..note(sign.kitPiece!)
        ..note(sign.kitPiece!);
    case MusicSign.trebleClef:
      e.note(67, 2);
    case MusicSign.bassClef:
      e.note(53, 2);
    case MusicSign.cClef:
      e.note(60, 2);
    case MusicSign.percussionClef:
      for (final piece in const [36, 38, 42, 50, 48, 45, 41, 49]) {
        e.note(piece, .75);
      }
    case MusicSign.timeSignature:
      final per = percussion ? 4 : 3;
      for (var i = 0; i < 2 * per; i++) {
        e.note(a, 1, i % per == 0 ? _loud : _soft);
      }
      e.count(per: per);
    case MusicSign.barLine:
      for (var i = 0; i < 8; i++) {
        e.note(a, 1, i % 4 == 0 ? _loud : _soft);
      }
      e.count();
    case MusicSign.ledgerLine:
      e
        ..note(64)
        ..note(62)
        ..note(60, 2);
    case MusicSign.tie:
      e
        ..note(a, 4)
        ..count();
    case MusicSign.slur:
      for (final pitch in const [65, 69, 67]) {
        e.note(pitch, 1, _medium, 1.05);
      }
    case MusicSign.brace:
      e
        ..with_(48, 2)
        ..note(64)
        ..note(67);
    case MusicSign.octave:
      e
        ..note(65)
        ..note(67)
        ..rest()
        ..note(77)
        ..note(79);
    case MusicSign.staccato:
      e
        ..note(a)
        ..note(a)
        ..rest()
        ..note(a, 1, _medium, .2)
        ..note(a, 1, _medium, .2);
    case MusicSign.repeatStart || MusicSign.repeatEnd:
      measures(const [0, 1, 0, 1]);
    case MusicSign.firstEnding || MusicSign.secondEnding:
      measures(const [0, 1, 0, 2]);
    case MusicSign.measureRepeat:
      measures(const [0, 0]);
    case MusicSign.segno || MusicSign.dalSegno:
      measures(const [0, 1, 2, 1, 2]);
    case MusicSign.coda:
      measures(const [0, 1, 0, 2]);
    case MusicSign.daCapo:
      measures(const [0, 1, 0, 1]);
    case MusicSign.fine:
      measures(const [0, 1, 0]);
    case MusicSign.pianissimo:
      compared(24);
    case MusicSign.piano:
      compared(_soft);
    case MusicSign.mezzoPiano:
      compared(66);
    case MusicSign.mezzoForte:
      compared(94);
    case MusicSign.forte:
      compared(_loud);
    case MusicSign.fortissimo:
      compared(127);
    case MusicSign.crescendo:
      for (var i = 0; i < 6; i++) {
        e.note(a, .5, 30 + 18 * i);
      }
    case MusicSign.decrescendo:
      for (var i = 0; i < 6; i++) {
        e.note(a, .5, 120 - 18 * i);
      }
    case MusicSign.accent:
      for (var i = 0; i < 4; i++) {
        e.note(a, 1, i == 2 ? 120 : 60);
      }
    case MusicSign.sforzando:
      for (var i = 0; i < 4; i++) {
        e.note(a, 1, i == 2 ? 127 : _soft);
      }
  }
}
