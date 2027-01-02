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

/// Every step of a lesson and the learning path, drawn by the real screens with
/// the lessons that ship (backend/content/courses), next to be compared with
/// `design/music/project/Refonte-{lecon-*,parcours}`. Tagged `golden` so the
/// cross-platform gate skips it; refresh with:
///   flutter test --tags golden test/screenshots/course_screens_test.dart \
///     --update-goldens
///
/// A phone in the dark theme and a computer in the light one are kept in the
/// repository. To draw the three formats in both themes, name a folder:
///   LESSON_SHOTS=/some/folder flutter test ... --update-goldens
@Tags(['golden'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/count_in.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/screens/app_shell.dart';
import 'package:music/screens/learning_path_screen.dart';
import 'package:music/screens/lesson_player_screen.dart';
import 'package:music/screens/placement_test_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/daily_session_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/streak_service.dart';
import 'package:music/services/token_store.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/state/daily_session_core.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/path_placement.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/streak_notifier.dart';
import 'package:music/state/today_ledger.dart';
import 'package:music/theme/cymbra_theme.dart';
import 'package:music/widgets/placement_question.dart';

import '../support/auth_fakes.dart';
import '../support/auth_harness.dart';
import '../support/daily_session_fakes.dart';
import '../support/fakes.dart';
import '../support/lesson_driver.dart';
import '../support/music_data_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/sample_home.dart';

const _corpusDir = '../../backend/content/courses';

Map<String, dynamic> _course(String id) =>
    jsonDecode(File('$_corpusDir/$id.json').readAsStringSync())
        as Map<String, dynamic>;

/// How many steps lead to the end of the lesson [id].
int _stepsOf(String id) =>
    ((_course(id)['content'] as Map)['blocks'] as List).length;

CourseListing _listing(String id) {
  final doc = _course(id);
  return CourseListing(
    id: doc['id'] as String,
    schemaVersion: doc['schemaVersion'] as int,
    track: doc['track'] as String,
    level: doc['level'] as String,
    unit: doc['unit'] as String,
    unitTitle: (doc['unitTitle'] as Map).cast<String, String>(),
    sortOrder: doc['sortOrder'] as int,
    title: (doc['title'] as Map).cast<String, String>(),
  );
}

class _FakeCatalog implements CourseCatalogService {
  _FakeCatalog(this.listings);
  final List<CourseListing> listings;
  @override
  Future<List<CourseListing>> listCourses() async => listings;
  @override
  Future<String?> getCourseManifestJson(String id) async =>
      jsonEncode(_course(id)['content']);
}

/// The pieces in progress of the drawings.
final _pieces = [
  for (final (id, title, composer, best) in [
    ('arabesque', 'Arabesque n° 1', 'Claude Debussy', 45.0),
    ('gymnopedie', 'Gymnopédie n° 1', 'Erik Satie', 52.0),
  ])
    PlayedPiece(
      entry: CatalogEntry(
        id: id,
        title: title,
        composer: composer,
        assetPath: 'x',
        level: PracticeLevel.intermediate,
        openingNotes:
            drawnOpenings[title] ??
            '1 G2 4 4/4 r/4 C5/8 E5/8 F5/8 G5/8 D5/8 B4/8 r/4',
        timeSig: id == 'arabesque' ? '4/4' : '3/4',
      ),
      instrument: AppInstrument.keyboard,
      playedAt: DateTime(2026, 12, 30),
      best: best,
      holdsPlace: true,
    ),
];

class _Played extends RecentPieces {
  _Played(this._pieces);
  final List<PlayedPiece> _pieces;
  @override
  Future<List<PlayedPiece>> build() async => _pieces;
}

class _FiveDays extends Streak {
  @override
  Future<StreakView> build() async => const StreakView(
    current: 5,
    longest: 5,
    playedToday: true,
    recoverable: false,
    recoverCost: 0,
    recoverableStreak: 0,
  );
}

final _all = Platform.environment['LESSON_SHOTS'];

const _formats = {
  'mobile': (
    size: Size(956, 440),
    padding: EdgeInsets.fromLTRB(62, 0, 62, 21),
    platform: TargetPlatform.iOS,
  ),
  'tablette': (
    size: Size(1376, 1032),
    padding: EdgeInsets.fromLTRB(0, 32, 0, 20),
    platform: TargetPlatform.iOS,
  ),
  'ordinateur': (
    size: Size(1440, 900),
    padding: EdgeInsets.zero,
    platform: TargetPlatform.macOS,
  ),
};

void main() {
  final ids =
      Directory(_corpusDir)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .map((f) => f.uri.pathSegments.last.replaceAll('.json', ''))
          .toList()
        ..sort();

  /// The lessons before [id], done.
  Set<String> before(String id) =>
      ids.takeWhile((other) => other != id).toSet();

  void shoot(
    String name,
    Widget home, {
    Set<String> completed = const {},
    List<PlayedPiece> pieces = const [],
    Map<ActivityKind, String> done = const {},
    bool window = false,
    String? startsAt = '',
    Future<void> Function(LessonDriver driver)? act,
  }) {
    for (final MapEntry(key: format, value: device) in _formats.entries) {
      for (final light in [false, true]) {
        final kept = light ? format == 'ordinateur' : format == 'mobile';
        if (_all == null && !kept) continue;
        final file = 'Refonte-$name${light ? '-clair' : ''}-$format';
        testWidgets(file, (tester) async {
          debugDefaultTargetPlatformOverride = device.platform;
          tester.view
            ..physicalSize = device.size
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final midi = FakeMidiService(ports: ['Piano'], connected: 'Piano');
          addTearDown(midi.close);
          final container = ProviderContainer(
            overrides: [
              // What the rail and the home under the path ask for.
              ...authOverrides(
                store: FakeTokenStore(
                  tokens: const StoredTokens(
                    accessToken: 'a',
                    refreshToken: 'r',
                  ),
                ),
                account: FakeAccountService(
                  account: fakeAccount(handle: 'ada'),
                ),
              ),
              musicDataServiceProvider.overrideWithValue(
                FakeMusicDataService(),
              ),
              playSyncServiceProvider.overrideWithValue(NothingPlayed()),
              dailySessionServiceProvider.overrideWithValue(
                FakeDailySessionServer()
                  ..placement = startsAt == null
                      ? null
                      : (lessonId: startsAt, placedAt: 1)
                  ..done.addAll([
                    for (final MapEntry(:key, :value) in done.entries)
                      (kind: key, id: value, day: '2026-12-31', at: 1),
                  ]),
              ),
              nowFnProvider.overrideWithValue(() => DateTime(2026, 12, 31, 18)),
              if (pieces.isNotEmpty)
                recentPiecesProvider.overrideWith(() => _Played(pieces)),
              streakProvider.overrideWith(_FiveDays.new),
              drumsEnabledProvider.overrideWithValue(true),
              scoreCatalogProvider.overrideWithValue(const []),
              communityInviteEnabledProvider.overrideWithValue(false),
              courseCatalogServiceProvider.overrideWithValue(
                _FakeCatalog([for (final id in ids) _listing(id)]),
              ),
              preferencesServiceProvider.overrideWithValue(
                FakePreferencesService({
                  'courses.completed.v1': jsonEncode(completed.toList()),
                  'app_theme': light ? 'light' : 'dark',
                  // Asked at the first launch, over the home.
                  InstrumentContext.prefsKey: jsonEncode({
                    'context': 'keyboard',
                    'choiceOffered': true,
                  }),
                }),
              ),
              audioServiceProvider.overrideWithValue(RecordingAudioService()),
              midiServiceProvider.overrideWithValue(midi),
            ],
          );
          // As in the app, who is there is known before any of these screens.
          container.read(sessionNotifierProvider);
          await tester.pump();
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildCymbraTheme(),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: const Locale('fr'),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    padding: device.padding,
                    viewPadding: device.padding,
                  ),
                  child: child!,
                ),
                home: RepaintBoundary(child: home),
              ),
            ),
          );
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 60));
          }
          await act?.call(LessonDriver(tester));
          await tester.pump(const Duration(milliseconds: 20));
          final folder = _all;
          await expectLater(
            window
                ? find.byType(MaterialApp)
                : find.byType(RepaintBoundary).first,
            matchesGoldenFile(
              folder == null ? 'shots/$file.png' : '$folder/$file.png',
            ),
          );
          // The home under the path keeps timers of its own.
          await tester.pumpWidget(const SizedBox());
          container.dispose();
          await tester.pump(const Duration(minutes: 1));
          debugDefaultTargetPlatformOverride = null;
        });
      }
    }
  }

  void lesson(
    String name,
    String id,
    int step, [
    Future<void> Function(LessonDriver driver)? act,
    Duration settle = const Duration(milliseconds: 500),
  ]) => shoot(
    name,
    LessonPlayerScreen(courseId: id),
    completed: before(id),
    act: (driver) async {
      await driver.pass(step);
      await driver.tester.pump(settle);
      await act?.call(driver);
    },
  );

  /// Waits for the end of a celebration.
  Future<void> celebrated(LessonDriver driver) =>
      driver.tester.pump(const Duration(seconds: 2));

  /// Waits for the "skip" that the drawings show.
  Future<void> skipShown(LessonDriver driver) =>
      driver.tester.pump(const Duration(seconds: 13));

  Future<void> openPath(LessonDriver driver) async {
    await driver.tester.tap(find.byKey(const Key('rail-path')));
    for (var i = 0; i < 10; i++) {
      await driver.tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byType(LearningPathScreen), findsOneWidget);
  }

  // Today's session, at the foot of the path.
  void session(
    String name, {
    required Set<String> completed,
    int pieces = 1,
    Map<ActivityKind, String> done = const {},
    bool goal = false,
    int minutes = 0,
  }) => shoot(
    name,
    const AppShell(),
    completed: completed,
    pieces: _pieces.take(pieces).toList(),
    done: done,
    window: goal,
    act: (driver) async {
      await openPath(driver);
      if (minutes > 0) {
        await ProviderScope.containerOf(
              driver.tester.element(find.byType(LearningPathScreen)),
            )
            .read(todayLedgerProvider.notifier)
            .practise('arabesque', Duration(minutes: minutes));
        await driver.tester.pump();
        await driver.tester.pump(const Duration(milliseconds: 500));
      }
      if (!goal) return;
      await driver.tester.tap(find.byKey(const Key('session-goal')));
      await driver.tester.pump();
      await driver.tester.pump(const Duration(milliseconds: 500));
    },
  );
  const lesson2 = 'sol-u2-02-noire-et-blanche';
  session('seance', completed: before(lesson2));
  session(
    'seance-en-cours',
    completed: {...before(lesson2), lesson2},
    done: {ActivityKind.lesson: lesson2},
  );
  session(
    'seance-morceau-commence',
    completed: {...before(lesson2), lesson2},
    done: {ActivityKind.lesson: lesson2},
    minutes: 1,
  );
  session(
    'seance-faite',
    completed: {...before(lesson2), lesson2},
    done: {ActivityKind.lesson: lesson2, ActivityKind.piece: 'arabesque'},
  );
  shoot(
    'seance-faite-mouvement',
    const AppShell(),
    completed: {...before(lesson2), lesson2},
    pieces: _pieces.take(1).toList(),
    done: {ActivityKind.lesson: lesson2},
    act: (driver) async {
      await openPath(driver);
      await ProviderScope.containerOf(
            driver.tester.element(find.byType(LearningPathScreen)),
          )
          .read(todayLedgerProvider.notifier)
          .practise('arabesque', const Duration(minutes: 3));
      await driver.tester.pump();
      await driver.tester.pump();
      // Once uncovered, then where the drawing is.
      await driver.tester.pump(const Duration(milliseconds: 300 + 1040));
    },
  );
  session('seance-premier-jour', completed: const {}, pieces: 0);
  session('seance-parcours-fini', completed: ids.toSet(), pieces: 2);
  session('seance-objectif', completed: before(lesson2), goal: true);
  lesson('lecon-texte', 'sol-u2-02-noire-et-blanche', 0);
  lesson('lecon-schema', 'sol-u1-02-la-portee', 1);
  lesson('lecon-schema-cle', 'sol-u1-03-la-cle-de-sol', 1);
  lesson('lecon-schema-noire', 'sol-u2-02-noire-et-blanche', 1);
  lesson('lecon-portee', 'sol-u2-02-noire-et-blanche', 3);
  lesson('lecon-portee-becarre', 'sol-u6-03-le-bemol-et-le-becarre', 1);
  lesson('lecon-touche', 'sol-u1-01-le-piano-et-le-do-central', 1, skipShown);
  lesson('lecon-touche-trois', 'sol-u1-01-le-piano-et-le-do-central', 3);
  lesson('lecon-jouer', 'sol-u1-04-do-re-mi', 2, (driver) async {
    await skipShown(driver);
    // The first note is do; the drawing shows ré.
    await driver.press('readplay-keyboard', 60);
    await driver.tester.pump(const Duration(milliseconds: 500));
  });
  lesson('lecon-aide', 'sol-u1-04-do-re-mi', 2, (driver) async {
    await skipShown(driver);
    await driver.press('readplay-keyboard', 60);
    await driver.tester.pump(const Duration(milliseconds: 500));
    await driver.press('readplay-keyboard', 64);
    await driver.press('readplay-keyboard', 65);
    await driver.tester.pump(const Duration(seconds: 4));
  });
  lesson('lecon-melodie', 'sol-u1-04-do-re-mi', 5);
  lesson('lecon-nommer', 'sol-u1-04-do-re-mi', 3, skipShown);
  lesson('lecon-placer', 'sol-u1-03-la-cle-de-sol', 4, (driver) async {
    await skipShown(driver);
    final target = driver.staff;
    expect(target.elements, isEmpty);
    for (final step in [0, 2, 4, 1, 3]) {
      await driver.touchStaff(step);
      if (driver.staff.elements.isNotEmpty) break;
      await driver.tester.pump(const Duration(milliseconds: 700));
    }
    await driver.tester.pump(const Duration(milliseconds: 400));
  });
  lesson('lecon-oreille', 'sol-u1-04-do-re-mi', 4, skipShown);
  lesson('lecon-rythme-pret', 'sol-u2-02-noire-et-blanche', 4, skipShown);
  lesson('lecon-rythme-jeu', 'sol-u2-02-noire-et-blanche', 4, (driver) async {
    await _tapRhythm(driver, taps: 1);
  });
  lesson('lecon-rythme-presque', 'sol-u2-02-noire-et-blanche', 4, (
    driver,
  ) async {
    await skipShown(driver);
    await _tapRhythm(driver, taps: 1);
    await driver.tester.pump(const Duration(seconds: 8));
  });
  lesson('lecon-rythme-decompte', 'sol-u2-02-noire-et-blanche', 4, (
    driver,
  ) async {
    await _countIn(driver);
  });
  lesson('lecon-rythme-attends', 'sol-u2-02-noire-et-blanche', 4, (
    driver,
  ) async {
    await skipShown(driver);
    await _countIn(driver);
    await driver.tester.tap(find.byKey(const Key('rhythm-count-in')));
    await driver.tester.pump(const Duration(seconds: 8));
  });
  lesson('lecon-rythme-rien', 'sol-u2-02-noire-et-blanche', 4, (driver) async {
    await skipShown(driver);
    await _tapRhythm(driver, taps: 0);
    await driver.tester.pump(const Duration(seconds: 8));
  });
  lesson('lecon-rythme-irregulier', 'sol-u2-02-noire-et-blanche', 4, (
    driver,
  ) async {
    await skipShown(driver);
    await _tapRhythm(driver, taps: 0);
    await driver.tester.pump(const Duration(milliseconds: 370));
    for (var i = 0; i < 3; i++) {
      await driver.tester.tap(find.byKey(const Key('rhythm-pad')));
      await driver.tester.pump(const Duration(milliseconds: 20));
    }
    await driver.tester.pump(const Duration(seconds: 8));
  });
  lesson('lecon-question', 'sol-u2-02-noire-et-blanche', 5, (driver) async {
    await driver.tester.tap(find.byKey(const Key('lesson-option-0')));
  });
  lesson('lecon-question-faux', 'sol-u2-02-noire-et-blanche', 5, (
    driver,
  ) async {
    await driver.tester.tap(find.byKey(const Key('lesson-option-1')));
  });
  lesson('lecon-question-bilan', 'sol-u2-06-bilan-rythme', 2, (driver) async {
    await driver.tester.tap(find.byKey(const Key('lesson-option-0')));
  });
  lesson('lecon-question-clavier', 'sol-u1-01-le-piano-et-le-do-central', 2, (
    driver,
  ) async {
    await driver.tester.tap(find.byKey(const Key('lesson-option-0')));
  });
  lesson('lecon-accord', 'sol-u7-03-la-triade-majeure', 2, (driver) async {
    await skipShown(driver);
    await driver.press('buildchord-keyboard', 60);
    await driver.press('buildchord-keyboard', 64);
  });
  lesson('lecon-finie', 'sol-u2-02-noire-et-blanche', 9, celebrated);

  // The celebrations, during them and after.
  lesson(
    'lecon-finie-mouvement',
    lesson2,
    9,
    (driver) => driver.tester.pump(const Duration(milliseconds: 260)),
    Duration.zero,
  );
  final lastOfUnit = ids.lastWhere((id) => id.startsWith('sol-u2-'));
  final steps = _stepsOf(lastOfUnit);
  final frozen = <String, Future<void> Function(LessonDriver)>{
    'chapitre-fini-mouvement': (driver) =>
        driver.tester.pump(const Duration(milliseconds: 800)),
    'chapitre-fini': celebrated,
  };
  for (final MapEntry(key: name, value: act) in frozen.entries) {
    lesson(name, lastOfUnit, steps, act, Duration.zero);
  }
  lesson('parcours-termine', ids.last, _stepsOf(ids.last), celebrated);

  // The placement test.
  const bassClef = 'sol-u4-01-la-cle-de-fa';
  shoot(
    'test-question',
    const AppShell(),
    window: true,
    startsAt: null,
    act: (driver) async {
      await openPath(driver);
      await driver.tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PlacementQuestion), findsOneWidget);
    },
  );
  shoot('parcours-acquis', const AppShell(), startsAt: bassClef, act: openPath);

  /// The test after [answers], then [act] on the exercise shown.
  void placement(
    String name,
    List<bool> answers, [
    List<int> keys = const [],
    int taps = 0,
    bool countIn = false,
  ]) => shoot(
    name,
    const AppShell(),
    window: true,
    act: (driver) async {
      await openPath(driver);
      openPlacementTest(driver.tester.element(find.byType(LearningPathScreen)));
      await driver.tester.pump();
      await driver.tester.pump(const Duration(milliseconds: 500));
      final test = ProviderScope.containerOf(
        driver.tester.element(find.byType(PlacementTestScreen)),
      ).read(placementTestProvider.notifier);
      for (final passed in answers) {
        test.answer(passed: passed);
      }
      await driver.tester.pump();
      await driver.tester.pump(const Duration(milliseconds: 500));
      for (final key in keys) {
        await driver.press('placement-keyboard', key);
      }
      if (taps > 0) await _tapRhythm(driver, taps: taps);
      if (countIn) await _countIn(driver);
    },
  );
  placement('test-notes', const [], [64]);
  placement('test-rythme', const [true], const [], 1);
  placement('test-rythme-decompte', const [true], const [], 0, true);
  placement('test-deux-mains', const [true, true, true], [64, 48]);
  placement('test-alterations', const [true, true, true, true, true], [67]);
  placement('test-resultat', const [true, true, true, false, false]);
  placement('test-debut', const [false, false]);
}

/// Starts the rhythm and stops at the third beat counted.
Future<void> _countIn(LessonDriver driver) async {
  await driver.tester.tap(find.byKey(const Key('rhythm-start')));
  await driver.tester.pump();
  CountIn shown() => driver.tester.widget(find.byType(CountIn));
  while (shown().left > 2) {
    await driver.tester.pump(const Duration(milliseconds: 20));
  }
}

/// Starts the rhythm, waits for the end of the count-in and taps the first
/// [taps] beats.
Future<void> _tapRhythm(LessonDriver driver, {required int taps}) async {
  final tester = driver.tester;
  await tester.tap(find.byKey(const Key('rhythm-start')));
  await tester.pump();
  while (find.byKey(const Key('rhythm-pad')).evaluate().isEmpty) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  for (var i = 0; i < taps; i++) {
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await tester.pump(const Duration(milliseconds: 900));
  }
}
