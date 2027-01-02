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

@Tags(['golden'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/screens/learning_path_screen.dart';
import 'package:music/screens/lesson_player_screen.dart';
import 'package:music/services/clock_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/session_summary.dart';

import '../state/music_data_erasure_test.mocks.dart'
    show MockConnectivityService;
import '../support/fakes.dart';
import '../support/notation_fakes.dart';
import '../support/player_harness.dart';
import '../support/run_ender.dart';
import '../support/screen_shots.dart';
import 'package:music/state/session_notifier.dart';
import '../support/session_fakes.dart';

const _id = 'sol-u1-07-au-clair-de-la-lune';

/// The lessons that ship.
class _Shipped implements CourseCatalogService {
  final lessons = {
    for (final file
        in Directory('../../backend/content/courses')
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      file.uri.pathSegments.last.replaceAll('.json', ''):
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
  };

  @override
  Future<List<CourseListing>> listCourses() async => [
    for (final doc in lessons.values)
      CourseListing(
        id: doc['id'] as String,
        schemaVersion: doc['schemaVersion'] as int,
        unit: doc['unit'] as String,
        unitTitle: (doc['unitTitle'] as Map).cast<String, String>(),
        sortOrder: doc['sortOrder'] as int,
        title: (doc['title'] as Map).cast<String, String>(),
      ),
  ];

  @override
  Future<String?> getCourseManifestJson(String id) async =>
      jsonEncode(lessons[id]!['content']);
}

/// The tune of the lesson, eight measures, with a note held by the left hand.
ScoreDocument _tune() {
  const time = TimeSignature(beats: 4, beatType: 4);
  const bars = [
    [('C', 1), ('C', 1), ('C', 1), ('D', 1)],
    [('E', 2), ('D', 2)],
    [('C', 1), ('E', 1), ('D', 1), ('D', 1)],
    [('C', 4)],
  ];
  const types = {1: 'quarter', 2: 'half', 4: 'whole'};
  return ScoreDocument(
    tempoMap: steadyTempo(90),
    mainTempo: 90,
    instruments: const [],
    playOrder: const [],
    meta: const ScoreMeta(title: 'Au clair de la lune'),
    staves: 2,
    attributes: const Attributes(
      divisions: 4,
      clefs: [
        Clef(staff: 1, sign: ClefSign.g, line: 2, positionDivisions: 0),
        Clef(staff: 2, sign: ClefSign.f, line: 4, positionDivisions: 0),
      ],
      keyFifths: 0,
      time: time,
    ),
    measures: [
      for (var bar = 0; bar < 8; bar++)
        NotationMeasure(
          repeats: noRepeats,
          index: bar,
          clefs: const [],
          keyFifths: 0,
          time: time,
          minWidth: 120,
          columns: const [],
          directions: const [],
          notes: [
            for (final (i, (step, beats)) in bars[bar % 4].indexed)
              noteEvent(
                pitch: Pitch(step: step, octave: 4, alter: 0),
                positionDivisions: bars[bar % 4]
                    .take(i)
                    .fold(0, (sum, note) => sum + note.$2 * 4),
                durationDivisions: beats * 4,
                noteType: types[beats],
              ),
            noteEvent(
              staff: 2,
              pitch: const Pitch(step: 'C', octave: 3, alter: 0),
              durationDivisions: 16,
              noteType: 'whole',
            ),
          ],
        ),
    ],
  );
}

enum _Shown { before, during, settings, reached, almost, done, path }

const _states = {
  'lecon-morceau-avant': _Shown.before,
  'lecon-morceau-pendant': _Shown.during,
  'lecon-morceau-reglages': _Shown.settings,
  'lecon-morceau-reussi': _Shown.reached,
  'lecon-morceau-presque': _Shown.almost,
  'lecon-morceau-deja': _Shown.done,
  'parcours-morceau': _Shown.path,
};

/// The lessons with a real piece, in the states of
/// `design/music/project/Refonte-<name>-*`.
void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  final courses = _Shipped();
  final unit = [
    for (final id in courses.lessons.keys)
      if (id.startsWith('sol-u1-') && id != _id) id,
  ];
  for (final MapEntry(key: state, value: shown) in _states.entries) {
    for (final shot in wholeShots()) {
      final name = 'Refonte-$state-${shot.suffix}';
      testWidgets(
        name,
        (t) => shot.on(() async {
          setDevice(t, shot);
          final h = PlayerHarness(t);
          await h.open(
            size: shot.size,
            locale: const Locale('fr'),
            document: _tune(),
            stored: {
              ...kSettingsSeen,
              'courses.completed.v1': jsonEncode(unit),
              if (shown == _Shown.done) ...{
                'courses.passed.v1': jsonEncode([_id]),
                'courses.stepbest.v1': jsonEncode({'$_id#1': 84}),
              },
            },
            overrides: [
              sessionNotifierProvider.overrideWith(FixedSession.new),
              courseCatalogServiceProvider.overrideWithValue(courses),
              // The lesson to review changes with the day.
              nowFnProvider.overrideWithValue(() => DateTime(2026, 12, 31, 18)),
              connectivityServiceProvider.overrideWithValue(
                MockConnectivityService(),
              ),
              performanceScorerProvider.overrideWith(RunEnder.new),
              // The rings of the notes just played fade with the frames.
              clockProvider.overrideWithValue(_FrameClock(t)),
            ],
            screen: shown == _Shown.path
                ? const LearningPathScreen()
                : const LessonPlayerScreen(courseId: _id),
          );
          if (shown != _Shown.path) {
            await t.tap(find.byKey(const Key('lesson-next')));
            await h.settle(20);
          }
          if (const {
            _Shown.during,
            _Shown.settings,
            _Shown.reached,
            _Shown.almost,
          }.contains(shown)) {
            await t.tap(find.byKey(const Key('piece-play')));
            await h.settle(30);
          }
          switch (shown) {
            case _Shown.during || _Shown.settings:
              h.player.startPlayback();
              // The first measure, then the note the piano waits for.
              for (final pitch in const [60, 60, 60, 62]) {
                for (var i = 0; i < 100 && !h.data.awaitsNote; i++) {
                  await h.settle(1);
                }
                h.midi.emit(noteOnEvent(pitch));
                await h.settle(2);
                h.midi.emit(noteOffEvent(pitch));
                await h.settle(2);
              }
              for (var i = 0; i < 100 && !h.data.awaitsNote; i++) {
                await h.settle(1);
              }
              expect(h.data.awaitsNote, isTrue);
              if (shown == _Shown.settings) {
                await t.tap(find.byTooltip('Réglages'));
              }
            case _Shown.reached || _Shown.almost:
              final missed = shown == _Shown.almost
                  ? const {4, 7, 8}
                  : const <int>{};
              final right = [
                for (final (i, note) in h.data.awaitedNotes.indexed)
                  if (note.staff == 1) (i, note),
              ];
              final result = SessionResult.fromJudgments(
                pieceId: 'au-clair-de-la-lune',
                title: 'Au clair de la lune',
                hands: 'right',
                judgments: [
                  for (final (rank, (i, note)) in right.indexed)
                    NoteJudgment(
                      noteIndex: i,
                      pitch: note.pitch,
                      startMs: note.startMs,
                      waitMode: true,
                      verdict: missed.contains(rank)
                          ? TimingVerdict.missed
                          : TimingVerdict.perfect,
                      timingOffsetMs: null,
                      reactionMs: 90,
                      sustainRatio: .9,
                    ),
                ],
                bestCombo: 9,
                playedAtMs: 0,
                speed: .5,
              );
              (h.container.read(performanceScorerProvider.notifier) as RunEnder)
                  .end(
                    SessionResult.fromJson({
                      ...result.toJson(),
                      'overallSyncPct': shown == _Shown.reached ? 84 : 48,
                    }),
                  );
            case _Shown.before || _Shown.done || _Shown.path:
              break;
          }
          await h.settle(30);
          await expectShot(name);
          await h.close();
        }),
      );
    }
  }
}

/// The time of the frames of a test, the same at each run.
class _FrameClock implements Clock {
  _FrameClock(this._tester);

  final WidgetTester _tester;

  @override
  int nowMs() => _tester.binding.clock.now().millisecondsSinceEpoch;
}
