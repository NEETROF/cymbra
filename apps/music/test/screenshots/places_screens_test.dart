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

/// The scores of the pieces played and the windows that change one in progress,
/// to be compared with `design/music/project/Refonte-{scores,echange,partiel-
/// echange,batterie-scores,batterie-echange}*`. The menu is not there. Tagged
/// `golden` so the cross-platform gate skips it; refresh with:
///   flutter test --tags golden test/screenshots/places_screens_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/my_scores_screen.dart';
import 'package:music/screens/swap_window.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/session_notifier.dart';

import '../support/localized.dart';
import '../support/played_samples.dart';
import '../support/prefs_fakes.dart';
import '../support/screen_shots.dart';

typedef _Scene = ({
  List<PlayedPiece> pieces,
  bool drums,
  Set<String> offline,

  /// Shows the window, or null for the page of the scores.
  void Function(BuildContext, WidgetRef)? window,
  String? tap,
});

_Scene _scores(
  List<PlayedPiece> pieces, {
  String? tap,
  Set<String> offline = const {},
  bool drums = false,
}) => (pieces: pieces, drums: drums, offline: offline, window: null, tap: tap);

final _day = DateTime(2026, 12, 15, 12);

List<PlayedPiece> _three({bool part = false}) => [
  part
      ? playedSample(
          'Arabesque n° 1',
          _day,
          [],
          holds: true,
          part: (part: (hand: 'right', muted: const {}), score: 85),
        )
      : playedSample('Arabesque n° 1', _day, [45], holds: true),
  playedSample('Gymnopédie n° 1', _day, [52], holds: true),
  playedSample('Frère Jacques', _day, [20], holds: true),
  playedSample('Prélude en mi mineur', _day, [35]),
];

final _beats = [
  playedSample('Rock syncopé', _day, [30, 45], holds: true),
  playedSample('Disco', _day, [50, 66, 72]),
];

final _scenes = <String, _Scene>{
  'scores': _scores(drawnPlayed(), tap: 'Menuet en sol'),
  'scores-longs': _scores(
    drawnPlayed(
      minuet:
          'D52 D61 D58 D70 G44 G57 D79 G63 G60 49 '
          'D85 G72 58 55 D92 G81 66 73 71 78',
      minuetCount: 34,
    ),
    tap: 'Menuet en sol',
  ),
  'scores-un-essai': _scores(drawnPlayed(), tap: 'Frère Jacques'),
  'scores-hors': _scores(
    drawnPlayed(),
    tap: 'Prélude en mi mineur',
    offline: {'catalog-Prélude en mi mineur', 'catalog-Sonatine op. 36 n° 1'},
  ),
  'scores-vide': _scores(const []),
  'scores-partiel': _scores(_three(part: true), tap: 'Arabesque n° 1'),
  'titres-longs-scores': _scores(
    longPlayed(drawnPlayed()),
    tap: 'Menuet en sol',
  ),
  'batterie-scores': _scores(_beats, drums: true),
  'batterie-titres-longs-scores': _scores(longPlayed(_beats), drums: true),
  'batterie-scores-partiel': _scores([
    playedSample(
      'Groove ouvert',
      playedNow,
      const [],
      mixed: mixedTries(playedNow, 'P62 P85 42 48'),
      holds: true,
    ),
    playedSample('Disco', _day, [40, 55], holds: true),
    playedSample(
      'Autour des fûts',
      _day,
      const [],
      mixed: mixedTries(_day, 'P15'),
      holds: true,
    ),
    playedSample('Rock basique', _day, [70, 82]),
  ], drums: true),
  'echange': (
    pieces: _three(),
    drums: false,
    offline: const {},
    window: (context, ref) =>
        unawaited(askForPlace(context, ref, drawnEntry('Lettre à Élise'))),
    tap: null,
  ),
  'titres-longs-echange': (
    pieces: longPlayed(_three()),
    drums: false,
    offline: const {},
    window: (context, ref) =>
        unawaited(askForPlace(context, ref, drawnEntry('Lettre à Élise'))),
    tap: null,
  ),
  'partiel-echange': (
    pieces: _three(part: true),
    drums: false,
    offline: const {},
    window: (context, ref) =>
        unawaited(askForPlace(context, ref, drawnEntry('Lettre à Élise'))),
    tap: null,
  ),
  'echange-accueil': (
    pieces: _three(),
    drums: false,
    offline: const {},
    window: (context, ref) =>
        unawaited(showSwapFromHome(context, ref, _three()[1])),
    tap: null,
  ),
};

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  for (final MapEntry(key: name, value: scene) in _scenes.entries) {
    for (final shot in contentShots()) {
      final file = 'Refonte-$name-${shot.suffix}';
      testWidgets(file, (tester) async {
        await shot.on(() async {
          setContent(tester, shot);
          final window = scene.window;
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                ...playedOverrides(
                  () => SampleRecentPieces(scene.pieces),
                  drums: scene.drums,
                  offline: scene.offline,
                  toDiscover: [
                    drawnEntry('Lettre à Élise'),
                    drawnEntry('Sonatine op. 36 n° 1'),
                  ],
                ),
                nowFnProvider.overrideWithValue(() => playedNow),
                canUseOnlineServicesProvider.overrideWithValue(true),
                preferencesServiceProvider.overrideWithValue(
                  FakePreferencesService({
                    'app_theme':
                        (shot.light
                                ? AppThemeChoice.light
                                : AppThemeChoice.dark)
                            .name,
                  }),
                ),
              ],
              child: localizedApp(
                Consumer(
                  builder: (context, ref, _) {
                    ref.watch(recentPiecesProvider);
                    return TextButton(
                      onPressed: () => window == null
                          ? openMyScores(context)
                          : window(context, ref),
                      child: const Text('open'),
                    );
                  },
                ),
                locale: const Locale('fr'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          if (scene.tap case final title?) {
            final row = find.byKey(Key('score-${drawnEntry(title).id}'));
            await tester.scrollUntilVisible(
              row,
              80,
              scrollable: find
                  .ancestor(
                    of: find.byWidgetPredicate(
                      (w) => '${w.key}'.contains('score-'),
                    ),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
            await Scrollable.ensureVisible(tester.element(row), alignment: .5);
            await tester.pumpAndSettle();
            await tester.tap(row);
            await tester.pumpAndSettle();
          }
          await expectShot(file);
        });
      });
    }
  }
}
