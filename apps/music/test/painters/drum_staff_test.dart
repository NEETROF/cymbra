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

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/drum_staff.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/drum_beams.dart';
import 'package:music/state/drum_kit.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/tuplet_groups.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/widgets/drum_staff_names.dart';
import 'package:music/widgets/player_page.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _drums = DrumStaff(
  names: [
    (label: 'Crash', diatonic: 40, foot: false),
    (label: 'Hi-hat', diatonic: 39, foot: false),
    (label: 'Snare', diatonic: 35, foot: false),
    (label: 'Kick', diatonic: 31, foot: true),
  ],
  and: '&',
  beatMs: 600,
);

/// Counts the pixels of [color] drawn by [painter].
Future<int> _countOf(CustomPainter painter, Color color, Size size) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final image = await recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  final data = (await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint32List();
  image.dispose();
  final wanted = Uint8List.fromList([
    (color.r * 255).round(),
    (color.g * 255).round(),
    (color.b * 255).round(),
    255,
  ]).buffer.asUint32List().single;
  return data.where((p) => p == wanted).length;
}

/// One bar where the snare is written first and a hi-hat with it.
ScoreDocument _hatInChord(HeadClass hat) {
  final groove = sampleOpenGrooveDocument();
  NoteEvent stroke(Unpitched piece, {bool chord = false}) => noteEvent(
    durationDivisions: 4,
    isChord: chord,
    stem: StemDir.up,
    unpitched: piece,
  );
  final bar = groove.measures.first;
  return ScoreDocument(
    tempoMap: groove.tempoMap,
    mainTempo: groove.mainTempo,
    instruments: groove.instruments,
    playOrder: const [],
    meta: groove.meta,
    staves: groove.staves,
    attributes: groove.attributes,
    measures: [
      NotationMeasure(
        index: 0,
        clefs: bar.clefs,
        keyFifths: 0,
        time: bar.time,
        minWidth: bar.minWidth,
        columns: const [],
        directions: const [],
        repeats: noRepeats,
        notes: [
          stroke(
            const Unpitched(
              displayStep: 'C',
              displayOctave: 5,
              gmNumber: 38,
              headClass: HeadClass.oval,
            ),
          ),
          stroke(
            Unpitched(
              displayStep: 'G',
              displayOctave: 5,
              gmNumber: 46,
              headClass: hat,
            ),
            chord: true,
          ),
        ],
      ),
    ],
  );
}

void main() {
  setUpAll(loadBravura);

  final palette = NotationPalette.drawn(
    NotationTheme.paper,
    CymbraTokens.light,
  );
  final document = withDrumBeams(sampleOpenGrooveDocument());
  final played = notationToTimedNotes(document);

  test('names too close to each other move apart around their middle', () {
    expect(DrumStaff.spread([10, 60], 20), [10, 60]);
    expect(DrumStaff.spread([10, 14, 60], 20), [2, 22, 60]);
    // A crowd that reaches the next name takes it in.
    expect(DrumStaff.spread([10, 14, 24], 20), [-4, 16, 36]);
  });

  test('the first name goes up, and leaves the others at their notes', () {
    List<double> place(List<double> heights, double space) =>
        DrumStaff.placeNames(heights, 20, staffSpace: space);
    expect(place([10, 60], 30), [10, 60]);
    expect(place([50, 60, 90], 40), [18, 60, 90]);
    // On a small staff, by the height of a name.
    expect(place([50, 60, 90], 10), [40, 60, 90]);
    expect(place([50], 10), [50]);
  });

  test('two measures a line, unless one of them needs the whole line', () {
    System line(List<int> measures) =>
        System(measures: Uint32List.fromList(measures), staves: 1);
    List<List<int>> lines(List<System> systems) => [
      for (final s in pairedSystems(systems)) s.measures.toList(),
    ];
    expect(
      lines([
        line([0, 1, 2]),
        line([3, 4]),
      ]),
      [
        [0, 1],
        [2, 3],
        [4],
      ],
    );
    expect(
      lines([
        line([0]),
        line([1, 2]),
      ]),
      [
        [0],
        [1, 2],
      ],
    );
  });

  for (final (name, size) in [
    ('desktop', const Size(1408, 540)),
    ('phone', const Size(832, 242)),
  ]) {
    test('the staff shows the names and the count on a $name', () async {
      StaffPainter staff(DrumStaff? drums) => StaffPainter(
        notes: played.notes,
        rests: played.rests,
        elapsedMs: 600,
        activeNotes: const {},
        bpm: 100,
        songEndMs: played.songEndMs,
        measureStartMs: played.measureStartMs,
        measureTimes: played.measureTimes,
        lookAheadMs: 3300,
        palette: palette,
        drums: drums,
      );
      // The names of the hands and the current beat add ink of their colour.
      final plain = staff(null), drawn = staff(_drums);
      for (final color in [palette.handRight, palette.accent]) {
        expect(
          await _countOf(drawn, color, size),
          greaterThan(await _countOf(plain, color, size)),
        );
      }
      expect(drawn.shouldRepaint(plain), isTrue);
    });
  }

  test('the page keeps its first line clear of the names', () {
    PartitionPainter page(DrumStaff? drums, List<MeasureHit> hits) =>
        PartitionPainter(
          document: document,
          systems: [
            for (var i = 0; i < 2; i++)
              System(measures: Uint32List.fromList([i]), staves: 1),
          ],
          elapsedMs: 600,
          measureStartMs: played.measureStartMs,
          songEndMs: played.songEndMs,
          palette: palette,
          hitRects: hits,
          drums: drums,
        );
    final named = <MeasureHit>[], bare = <MeasureHit>[];
    const size = Size(1300, 600);
    final canvas = Canvas(ui.PictureRecorder());
    page(_drums, named).paint(canvas, size);
    page(null, bare).paint(canvas, size);
    // What is touched is where it is drawn: only the first line moves.
    expect(named.first.rect.left, greaterThan(bare.first.rect.left + 40));
    expect(named.first.rect.right, bare.first.rect.right);
    expect(named.last.rect.left, bare.last.rect.left);
  });

  test('an open hi-hat struck with the snare keeps its circle', () async {
    const size = Size(1300, 600);
    Future<List<int>> ink(HeadClass hat) async {
      final document = _hatInChord(hat);
      final played = notationToTimedNotes(document);
      return [
        for (final painter in <CustomPainter>[
          PartitionPainter(
            document: document,
            systems: [
              System(measures: Uint32List.fromList([0]), staves: 1),
            ],
            measureStartMs: played.measureStartMs,
            songEndMs: played.songEndMs,
            palette: palette,
            drums: _drums,
          ),
          StaffPainter(
            notes: played.notes,
            elapsedMs: 0,
            activeNotes: const {},
            bpm: 100,
            songEndMs: played.songEndMs,
            measureStartMs: played.measureStartMs,
            palette: palette,
            drums: _drums,
          ),
        ])
          await _countOf(painter, palette.ink, size),
      ];
    }

    final open = await ink(HeadClass.xOpen), closed = await ink(HeadClass.x);
    expect(open.first, greaterThan(closed.first), reason: 'page');
    expect(open.last, greaterThan(closed.last), reason: 'staff');
  });

  test('a triplet of two pieces struck together is one group of three', () {
    NoteEvent stroke(int at, {bool chord = false}) => noteEvent(
      positionDivisions: at,
      durationDivisions: 4,
      noteType: 'eighth',
      isChord: chord,
      tuplet: const Tuplet(actual: 3, normal: 2),
    );
    final groups = tupletGroupsOf([
      for (final at in [0, 4, 8, 12, 16, 20]) ...[
        stroke(at),
        stroke(at, chord: true),
      ],
    ]);
    expect(
      [for (final g in groups) (g.from, g.members.length)],
      [(0, 6), (12, 6)],
    );
  });

  test('the pedal of the hi-hat is named in the colour of the foot', () {
    TimedNote stroke(int gm, int height) =>
        TimedNote(pitch: gm, startMs: 0, durationMs: 1, diatonic: height);
    final notes = [
      stroke(42, 39),
      stroke(38, 35),
      stroke(44, 29),
      stroke(36, 31),
    ];
    final names = drumStaffOf(
      lookupAppLocalizations(const Locale('en')),
      PlayerData(
        isPercussion: true,
        notes: notes,
        drumLanes: deriveDrumLanes(notes),
      ),
    )!.names;
    expect(
      {for (final n in names) n.diatonic: n.foot},
      {39: false, 35: false, 29: true, 31: true},
    );
  });
}
