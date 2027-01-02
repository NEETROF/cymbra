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

/// The screens of play, to be compared with the drawings of the same name in
/// `design/music/project`. The pieces are short ones made for the tests, so
/// only the notes differ. Tagged `golden` so the cross-platform gate skips it;
/// refresh with:
///   flutter test --tags golden test/screenshots/player_screens_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/measure_bar.dart';
import 'package:music/screens/play_settings_panel.dart';
import 'package:music/services/clock_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_setup.dart';
import 'package:music/state/daily_session.dart';
import 'package:music/state/drum_kit.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/today_ledger.dart';
import 'package:music/widgets/session_ring.dart';

import '../state/music_data_erasure_test.mocks.dart'
    show MockConnectivityService;
import '../support/daily_session_fakes.dart';
import '../support/notation_fakes.dart';
import '../support/opening_document.dart';
import '../support/ornament_fakes.dart';
import '../support/player_harness.dart';
import '../support/screen_shots.dart';

/// Only moves when told: the marks of the notes played fade with it.
class _Clock implements Clock {
  int ms = 0;

  @override
  int nowMs() => ms;
}

final _clock = _Clock();

typedef _Scene = ({
  RenderMode mode,
  ScoreDocument Function() document,
  bool drums,
  bool phone,
  double at,
  Map<String, String> stored,
  Future<void> Function(PlayerHarness)? go,
  CatalogEntry? piece,
});

_Scene _piano(
  RenderMode mode, {
  ScoreDocument Function() document = openingDocument,
  double at = 6300,
  bool phone = true,
  Map<String, String> stored = kSettingsSeen,
  Future<void> Function(PlayerHarness)? go,
  CatalogEntry? piece,
}) => (
  mode: mode,
  document: document,
  drums: false,
  phone: phone,
  at: at,
  stored: stored,
  go: go,
  piece: piece,
);

_Scene _drums(
  RenderMode mode, {
  double at = 3000,
  bool phone = true,
  Map<String, String> stored = kSettingsSeen,
  Future<void> Function(PlayerHarness)? go,
  CatalogEntry? piece,
}) => (
  mode: mode,
  document: sampleOpenGrooveDocument,
  drums: true,
  phone: phone,
  at: at,
  stored: stored,
  go: go,
  piece: piece,
);

Future<void> Function(PlayerHarness) _settings(String tab) => (h) async {
  await h.tap(find.byTooltip('Réglages'));
  await h.tap(find.text(tab));
  // Until the ripple is gone.
  await h.settle(20);
};

/// The piece opened holds a place: it was played, and not well enough yet.
Future<void> _inProgress(PlayerHarness h) async {
  final c = h.container;
  await c
      .read(recentPiecesProvider.notifier)
      .markPlayed(
        c.read(selectedScoreProvider)!,
        isPercussion: h.data.isPercussion,
      );
  await h.settle();
}

Future<void> _pause(PlayerHarness h) async {
  h.player.setPlaying(false);
  await h.settle();
}

Future<void> _leave(PlayerHarness h) async {
  await h.tester.binding.handlePopRoute();
  await h.settle(20);
}

/// Chooses the second and third bars, by sliding along the measures.
Future<void> _passage(PlayerHarness h) async {
  final box = h.tester.getRect(find.byType(MeasureBar));
  final bars = h.tester
      .widget<MeasureBar>(find.byType(MeasureBar))
      .notes
      .length;
  double at(int bar) => box.left + box.width * (bar + .5) / bars;
  final finger = await h.tester.startGesture(Offset(at(1), box.center.dy));
  await finger.moveTo(Offset(at(1) + 30, box.center.dy));
  await finger.moveTo(Offset(at(2), box.center.dy));
  await finger.up();
  await h.settle();
  // The page is still sliding in.
  await h.tester.pump(const Duration(milliseconds: 600));
}

/// Neither ornament was explained yet.
final _noSignSeen = {
  for (final MapEntry(:key, :value) in kSettingsSeen.entries)
    if (!key.contains('ornament')) key: value,
};

/// Opened a first piece on both instruments, but never saw the tour.
const _tour = {
  PlayerSetupNotifier.pianoKey: 'true',
  PlayerSetupNotifier.drumsKey: 'true',
};

/// The step of the tour after [before] others.
Future<void> Function(PlayerHarness) _step(int before) => (h) async {
  for (var i = 0; i < before; i++) {
    await h.tap('tour-next');
  }
  await h.settle(20);
};

/// Holds a finger on the first sign from the left that [title] names.
Future<void> Function(PlayerHarness) _hold(String title) => (h) async {
  await _pause(h);
  // Below the bar of measures, where a finger chooses a passage.
  final top = h.tester.getRect(find.byType(MeasureBar)).bottom + 8;
  for (var x = 80.0; x < 1300; x += 20) {
    for (var y = top; y < top + 340; y += 12) {
      await h.tester.longPressAt(Offset(x, y));
      await h.settle(2);
      if (find.text(title).evaluate().isNotEmpty) return h.settle(12);
      final other = find.byKey(const Key('notation-help-close'));
      if (other.evaluate().isNotEmpty) await h.tap(other);
    }
  }
  fail('no sign is called $title');
};

/// Opens the page of [key] from the sound settings.
Future<void> Function(PlayerHarness) _choice(String key) => (h) async {
  await _settings('Son')(h);
  await h.tap(key);
  await h.settle(20);
};

CatalogEntry _piece(String title, String composer) => CatalogEntry(
  id: 'sample',
  title: title,
  composer: composer,
  assetPath: 'assets/scores/beginner/sample.musicxml',
  level: PracticeLevel.intermediate,
);

/// The piece of the day, played for so long before what is shown.
Future<void> Function(PlayerHarness) _practised(
  int minutes, {
  bool explained = false,
}) => (h) async {
  final c = h.container;
  await c
      .read(todayLedgerProvider.notifier)
      .practise(
        sessionPieceId(c.read(selectedScoreProvider)!),
        Duration(minutes: minutes),
      );
  await h.settle(20);
  if (!explained) return;
  await h.tester.longPress(find.byType(SessionRing));
  await h.settle(20);
};

const _tourSteps = ['att', 'pass', 'vues', 'reg', 'signe'];

final _scenes = <String, _Scene>{
  'titres-longs-lecteur': _piano(
    RenderMode.synthesia,
    piece: _piece(
      '12 Variations sur « Ah ! vous dirai-je, maman », K. 265, en do majeur',
      'W. A. Mozart',
    ),
  ),
  'batterie-titres-longs-lecteur': _drums(
    RenderMode.synthesia,
    piece: _piece(
      'Rock basique avec grosse caisse sur un et trois et charley en croches',
      'Cymbra',
    ),
  ),
  for (final (before, step) in _tourSteps.indexed) ...{
    'visite-$step': _piano(
      RenderMode.synthesia,
      at: 0,
      stored: _tour,
      go: _step(before),
    ),
    'batterie-visite-$step': _drums(
      RenderMode.synthesia,
      at: 0,
      stored: _tour,
      go: _step(before),
    ),
  },
  'lecteur': _piano(RenderMode.synthesia),
  'lecteur-portee': _piano(RenderMode.staff),
  'lecteur-partition': _piano(RenderMode.partition, phone: false),
  'lecteur-pause': _piano(RenderMode.synthesia, phone: false, go: _pause),
  'compte-a-rebours': _piano(RenderMode.synthesia, at: -1),
  'lecteur-seance-anneau': _piano(RenderMode.staff, go: _practised(1)),
  'lecteur-seance-faite': _piano(RenderMode.staff, go: _practised(3)),
  'lecteur-seance-bulle': _piano(
    RenderMode.staff,
    go: _practised(1, explained: true),
  ),
  'lecteur-seance-faite-bulle': _piano(
    RenderMode.staff,
    go: _practised(3, explained: true),
  ),
  'passage': _piano(RenderMode.staff, at: 0, go: _passage),
  'lecteur-quitter': _piano(RenderMode.synthesia, go: _leave),
  'batterie-quitter': _drums(RenderMode.synthesia, go: _leave),
  'reglages-jouer': _piano(RenderMode.synthesia, go: _settings('Jouer')),
  'partiel-reglages-jouer': _piano(
    RenderMode.synthesia,
    go: (h) async {
      await _inProgress(h);
      await _settings('Jouer')(h);
      await h.tap(
        find.descendant(
          of: find.byType(PlaySettingsPanel),
          matching: find.text('Main droite'),
        ),
      );
      await h.settle(20);
    },
  ),
  'reglages-affichage': _piano(
    RenderMode.synthesia,
    go: _settings('Affichage'),
  ),
  'reglages-son': _piano(RenderMode.synthesia, go: _settings('Son')),
  'reglages-premiere-fois': _piano(
    RenderMode.synthesia,
    at: 0,
    stored: const {},
  ),
  'ornement-portee': _piano(
    RenderMode.staff,
    document: trillDocument,
    at: trillStartMs,
  ),
  'ornement-cascade': _piano(
    RenderMode.synthesia,
    document: trillDocument,
    at: trillStartMs,
  ),
  'ornement-nouveau-seul': _piano(
    RenderMode.staff,
    document: trillDocument,
    at: 0,
    stored: _noSignSeen,
  ),
  'ornement-nouveau': _piano(
    RenderMode.staff,
    document: () =>
        ornamentsDocument(const [OrnamentKind.trill, OrnamentKind.mordent]),
    at: 0,
    stored: _noSignSeen,
  ),
  'bulle-signe': _piano(RenderMode.staff, go: _hold('Clé de sol')),
  'batterie-bulle-signe': _drums(
    RenderMode.staff,
    // The open hi-hat of the first bar is still ahead.
    at: 600,
    go: _hold('Charley ouvert'),
  ),
  'ornement-signe': _piano(
    RenderMode.staff,
    document: trillDocument,
    at: trillStartMs,
    go: _hold('Trille'),
  ),
  'choix-clavier': _piano(RenderMode.synthesia, go: _choice('instrument')),
  'choix-sortie': _piano(RenderMode.synthesia, go: _choice('sound-output')),
  'batterie-choix-batterie': _drums(
    RenderMode.synthesia,
    go: _choice('instrument'),
  ),
  'batterie-cascade': _drums(RenderMode.synthesia),
  'batterie-portee': _drums(RenderMode.staff),
  'batterie-partition': _drums(RenderMode.partition, phone: false),
  'batterie-scene': _drums(RenderMode.stage),
  'batterie-compte-a-rebours': _drums(RenderMode.synthesia, at: -1),
  'batterie-reglages-jouer': _drums(
    RenderMode.synthesia,
    go: _settings('Jouer'),
  ),
  'batterie-partiel-reglages-jouer': _drums(
    RenderMode.synthesia,
    go: (h) async {
      await _inProgress(h);
      h.player.muteDrumPiece(kKickPieceId);
      await _settings('Jouer')(h);
    },
  ),
  'batterie-reglages-affichage': _drums(
    RenderMode.synthesia,
    go: _settings('Affichage'),
  ),
  'batterie-reglages-son': _drums(RenderMode.synthesia, go: _settings('Son')),
  'batterie-reglages-premiere-fois': _drums(
    RenderMode.synthesia,
    at: 0,
    stored: const {},
  ),
};

/// Plays every note up to the one awaited at [ms], or up to the "3" of the
/// count when negative.
Future<void> _playTo(PlayerHarness h, double ms) async {
  if (ms < 0) {
    h.player
      ..toggleWaitMode()
      ..startPlayback()
      ..advance(100);
    return h.settle();
  }
  h.player.startPlayback();
  for (var frame = 0; frame < 2000; frame++) {
    h.player.advance(20);
    if (!h.data.blocked) continue;
    if (h.data.elapsedMs >= ms) break;
    final awaited = {...h.data.expectedKeys};
    awaited.forEach(h.player.noteOn);
    awaited.forEach(h.player.noteOff);
  }
  expect(h.data.blocked, isTrue, reason: 'the piece ended before $ms');
  // Until the marks of the notes played are gone.
  _clock.ms += 1000;
  await h.settle(30);
}

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  for (final MapEntry(key: name, value: scene) in _scenes.entries) {
    for (final shot in wholeShots(phone: scene.phone)) {
      final file = 'Refonte-$name-${shot.suffix}';
      testWidgets(file, (tester) async {
        await shot.on(() async {
          setDevice(tester, shot);
          final h = PlayerHarness(tester);
          await h.open(
            size: shot.size,
            port: scene.drums ? 'TD-17' : 'Piano',
            locale: const Locale('fr'),
            document: scene.document(),
            stored: scene.stored,
            overrides: [
              clockProvider.overrideWithValue(_clock),
              connectivityServiceProvider.overrideWithValue(
                MockConnectivityService(),
              ),
              if (name.startsWith('lecteur-seance'))
                ...pieceOfTheDay(_piece('Arabesque n° 1', 'Claude Debussy')),
            ],
            piece:
                scene.piece ??
                (scene.drums
                    ? _piece('Groove ouvert', 'Cymbra')
                    : _piece('Arabesque n° 1', 'Claude Debussy')),
          );
          h.player.setMode(scene.mode);
          await h.settle();
          if (scene.at != 0) await _playTo(h, scene.at);
          if (scene.piece case final piece?) {
            // Over the name written in the short piece of the tests.
            h.player.state = h.data.copyWith(title: piece.title);
            await h.settle();
          }
          await scene.go?.call(h);
          await expectShot(file);
          await h.close();
        });
      });
    }
  }
}
