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

import 'package:flutter/foundation.dart';

import '../src/rust/api/musicxml.dart';
import 'note_label.dart';
import 'notation_playback.dart' show diatonicOfPitch, midiOfPitch;

export '../src/rust/api/musicxml.dart' show OrnamentKind;

/// A note an ornament asks for: its key, and the degree it is written on.
@immutable
class OrnamentNote {
  const OrnamentNote({required this.pitch, required this.diatonic});

  factory OrnamentNote.of(Pitch pitch) =>
      OrnamentNote(pitch: midiOfPitch(pitch), diatonic: diatonicOfPitch(pitch));

  final int pitch;
  final int diatonic;

  NoteName get name => noteNameFor(pitch: pitch, diatonic: diatonic);

  @override
  bool operator ==(Object other) =>
      other is OrnamentNote &&
      other.pitch == pitch &&
      other.diatonic == diatonic;

  @override
  int get hashCode => Object.hash(pitch, diatonic);
}

/// The ornament sign of a note, with the notes to play for it.
@immutable
class NoteOrnament {
  const NoteOrnament({
    required this.kind,
    required this.note,
    this.above,
    this.below,
    this.leftHand = false,
  });

  /// The ornament [written] carries, if any.
  static NoteOrnament? of(NoteEvent written) {
    final (ornament, pitch) = (written.ornament, written.pitch);
    if (ornament == null || pitch == null) return null;
    final (above, below) = (ornament.above, ornament.below);
    return NoteOrnament(
      kind: ornament.kind,
      note: OrnamentNote.of(pitch),
      above: above == null ? null : OrnamentNote.of(above),
      below: below == null ? null : OrnamentNote.of(below),
      leftHand: written.staff >= 2,
    );
  }

  final OrnamentKind kind;

  /// The written note.
  final OrnamentNote note;
  final OrnamentNote? above;
  final OrnamentNote? below;

  /// Whether the left hand plays it, which gives its keys their colour.
  final bool leftHand;

  /// The notes played besides the written one.
  Iterable<OrnamentNote> get neighbours => [?above, ?below];

  /// The neighbour shown on the keyboard and in the cascade. A turn has two and
  /// shows none: its explanation gives them in order.
  OrnamentNote? get shownNeighbour =>
      kind == OrnamentKind.turn ? null : above ?? below;

  /// The notes in the order they are played. A trill goes on with these two.
  List<OrnamentNote> get played => switch (kind) {
    OrnamentKind.trill => [note, ?above],
    OrnamentKind.mordent => [note, ?above, note],
    OrnamentKind.lowerMordent => [note, ?below, note],
    OrnamentKind.turn => [?above, note, ?below, note],
  };

  /// Whether [pitch] is one of its notes.
  bool holds(int pitch) =>
      pitch == note.pitch || pitch == above?.pitch || pitch == below?.pitch;

  @override
  bool operator ==(Object other) =>
      other is NoteOrnament &&
      other.kind == kind &&
      other.note == note &&
      other.above == above &&
      other.below == below &&
      other.leftHand == leftHand;

  @override
  int get hashCode => Object.hash(kind, note, above, below, leftHand);
}
