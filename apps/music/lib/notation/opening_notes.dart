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

/// The opening notes of a piece, read from the text the server sends with a list
/// (change: add-music-opening-notes). The grammar is a contract, documented in
/// `crates/musicxml-core/src/opening.rs`.
library;

import 'package:flutter/foundation.dart';

/// The only version of the text this app draws.
const _knownVersion = '1';

enum OpeningClef { treble, bass, alto, percussion }

enum OpeningHead { oval, cross, openCross }

/// One written position on the staff.
@immutable
class OpeningNote {
  const OpeningNote({
    required this.degree,
    this.accidental = '',
    this.head = OpeningHead.oval,
  });

  /// Rank on an endless staff: 7 per octave, C0 = 0.
  final int degree;

  /// `#`, `##`, `b`, `bb`, `n`, or empty when nothing is engraved.
  final String accidental;
  final OpeningHead head;
}

/// A note, a chord of drum hits, or a rest.
@immutable
class OpeningEvent {
  const OpeningEvent({
    required this.notes,
    required this.value,
    this.dots = 0,
    this.actual = 1,
    this.normal = 1,
    this.fillsBar = false,
  });

  /// Lowest first; empty for a rest.
  final List<OpeningNote> notes;

  /// Written value as a denominator (4 = quarter), 0 for a breve.
  final int value;
  final int dots;

  /// Tuplet ratio, `actual` in the time of `normal`; 1:1 outside a tuplet.
  final int actual;
  final int normal;

  /// A rest that lasts as long as its bar, whatever the metre.
  final bool fillsBar;

  bool get isRest => notes.isEmpty;
  bool get isTuplet => actual != normal;

  /// In quarter notes; 0 for a rest that [fillsBar].
  double get quarters {
    if (fillsBar) return 0;
    final plain = value == 0 ? 8.0 : 4 / value;
    return plain * (2 - 1 / (1 << dots)) * normal / actual;
  }
}

/// The opening of a piece: what stands at the head of the staff, then its bars.
@immutable
class OpeningNotes {
  const OpeningNotes({
    required this.clef,
    required this.clefLine,
    required this.keyFifths,
    required this.beats,
    required this.beatType,
    required this.voices,
  });

  final OpeningClef clef;

  /// Line the clef sits on, counted from the bottom. Unused on a drum staff.
  final int clefLine;

  /// Position on the circle of fifths, negative for flats.
  final int keyFifths;

  /// Metre; both 0 when unknown.
  final int beats;
  final int beatType;

  /// One list of bars, or two for a drum bar with a voice for the feet. Empty
  /// for a staff without notes.
  final List<List<List<OpeningEvent>>> voices;

  bool get isDrums => clef == OpeningClef.percussion;
  bool get hasNotes => voices.isNotEmpty;

  /// Length of a full bar in quarter notes, 0 when the metre is unknown.
  double get barQuarters => beatType == 0 ? 0 : beats * 4 / beatType;

  /// A beat in quarter notes, a dotted one in compound time.
  double get beatQuarters {
    if (beatType == 0) return 1;
    final compound = beatType >= 8 && beats % 3 == 0;
    return (compound ? 3 : 1) * 4 / beatType;
  }

  /// The head of a staff without notes, for a piece whose opening is not known
  /// (drawings 202 to 205). An unknown metre is left out.
  factory OpeningNotes.plain({required bool drums, String? timeSignature}) {
    final (beats, beatType) = _metre(timeSignature ?? '') ?? (0, 0);
    return OpeningNotes(
      clef: drums ? OpeningClef.percussion : OpeningClef.treble,
      clefLine: 2,
      keyFifths: 0,
      beats: beats,
      beatType: beatType,
      voices: const [],
    );
  }

  /// Reads [text], or gives `null` when it is absent, unreadable or of a version
  /// this app does not know: the card is then the plain one.
  static OpeningNotes? tryParse(String? text) {
    if (text == null) return null;
    final tokens = text.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.length < 5 || tokens.first != _knownVersion) return null;
    final clef = _clef(tokens[1]);
    final key = int.tryParse(tokens[2]);
    final metre = _metre(tokens[3]);
    if (clef == null || key == null || key.abs() > 7 || metre == null) {
      return null;
    }
    final voices = <List<List<OpeningEvent>>>[
      [[]],
    ];
    for (final token in tokens.skip(4)) {
      if (token == '|') {
        voices.last.add([]);
      } else if (token == '&') {
        voices.add([[]]);
      } else {
        final event = _event(token);
        if (event == null) return null;
        voices.last.last.add(event);
      }
    }
    for (final voice in voices) {
      if (voice.length > 1 && voice.last.isEmpty) voice.removeLast();
    }
    final (sign, line) = clef;
    final drums = sign == OpeningClef.percussion;
    final wellFormed =
        voices.length <= (drums ? 2 : 1) &&
        voices.every((v) => v.every((bar) => bar.isNotEmpty)) &&
        voices.any((v) => v.any((bar) => bar.any((e) => !e.isRest)));
    if (!wellFormed) return null;
    return OpeningNotes(
      clef: sign,
      clefLine: line,
      keyFifths: key,
      beats: metre.$1,
      beatType: metre.$2,
      voices: voices,
    );
  }
}

(OpeningClef, int)? _clef(String token) {
  if (token == 'P') return (OpeningClef.percussion, 0);
  if (token.length != 2) return null;
  final line = int.tryParse(token[1]);
  if (line == null || line < 1 || line > 5) return null;
  return switch (token[0]) {
    'G' => (OpeningClef.treble, line),
    'F' => (OpeningClef.bass, line),
    'C' => (OpeningClef.alto, line),
    _ => null,
  };
}

(int, int)? _metre(String token) {
  final match = RegExp(r'^(\d{1,2})/(\d{1,2})$').firstMatch(token);
  if (match == null) return null;
  final beats = int.parse(match[1]!);
  final type = int.parse(match[2]!);
  return beats == 0 || type == 0 ? null : (beats, type);
}

final _value = RegExp(r'^(0|1|2|4|8|16|32|64|128)(\.{0,3})(?:~(\d+):(\d+))?$');
final _note = RegExp(r'^([A-G])(##|#|bb|b|n)?(\d)([xo])?$');

OpeningEvent? _event(String token) {
  if (token == 'R') {
    return const OpeningEvent(notes: [], value: 1, fillsBar: true);
  }
  final slash = token.lastIndexOf('/');
  if (slash < 1) return null;
  final value = _value.firstMatch(token.substring(slash + 1));
  if (value == null) return null;
  final actual = int.parse(value[3] ?? '1');
  final normal = int.parse(value[4] ?? '1');
  if (actual == 0 || normal == 0) return null;
  final notes = <OpeningNote>[];
  final body = token.substring(0, slash);
  if (body != 'r') {
    for (final part in body.split('+')) {
      final note = _note.firstMatch(part);
      if (note == null) return null;
      notes.add(
        OpeningNote(
          degree: int.parse(note[3]!) * 7 + 'CDEFGAB'.indexOf(note[1]!),
          accidental: note[2] ?? '',
          head: switch (note[4]) {
            'x' => OpeningHead.cross,
            'o' => OpeningHead.openCross,
            _ => OpeningHead.oval,
          },
        ),
      );
    }
    notes.sort((a, b) => a.degree.compareTo(b.degree));
  }
  return OpeningEvent(
    notes: notes,
    value: int.parse(value[1]!),
    dots: value[2]!.length,
    actual: actual,
    normal: normal,
  );
}
