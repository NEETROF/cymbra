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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/tour_step.dart';
import 'package:music/state/coaching_notifier.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_setup.dart';

import '../support/notation_fakes.dart';
import '../support/player_harness.dart';

/// A player who has opened a first piece, and never seen the tour.
const _secondPiece = {
  PlayerSetupNotifier.pianoKey: 'true',
  PlayerSetupNotifier.drumsKey: 'true',
};

void main() {
  TourStep step(WidgetTester t) => t.widget(find.byType(TourStep));

  testWidgets('the first piece shows the settings, not the tour', (t) async {
    final h = PlayerHarness(t);
    await h.open(stored: const {});
    expect(find.byKey(const Key('play-settings-done')), findsOneWidget);
    expect(find.byType(TourStep), findsNothing);
    await h.close();
  });

  testWidgets('the second piece starts with the tour, on the real controls', (
    t,
  ) async {
    final h = PlayerHarness(t);
    await h.open(stored: _secondPiece);

    for (final (title, control) in [
      ('Wait for me', find.byKey(const Key('wait-mode'))),
      ('Choose a passage', find.byKey(const Key('player-measures'))),
      ('Change the view', find.text('Cascade')),
      ('Your settings', find.byTooltip('Settings')),
    ]) {
      expect(step(t).title, title);
      expect(
        step(t).target!.inflate(1).contains(t.getCenter(control)),
        isTrue,
        reason: title,
      );
      await h.tap('tour-next');
    }

    // The sign is shown on the staff, and the view comes back after it.
    expect(h.data.mode, RenderMode.staff);
    expect(step(t).target, isNotNull);
    expect(find.byKey(const Key('tour-skip')), findsNothing);
    await h.tap('tour-next');
    expect(find.byType(TourStep), findsNothing);
    expect(h.data.mode, RenderMode.synthesia);
    expect(h.data.armed, isTrue);
    expect(h.prefs.store[CoachHint.playerTour.prefsKey], 'true');
    await h.close();
  });

  testWidgets('nothing plays while the tour is shown', (t) async {
    final h = PlayerHarness(t);
    await h.open(stored: _secondPiece);
    expect(h.data.armed, isFalse);

    // The notes the piece expects, and its play button, under the tour.
    for (final pitch in h.data.expectedKeys.toList()) {
      h.player.noteOn(pitch);
    }
    await t.tap(find.byKey(const Key('play-pause')), warnIfMissed: false);
    await h.settle();
    expect(h.data.isPlaying, isFalse);
    expect(h.data.countdownMs, 0);
    expect(find.byType(TourStep), findsOneWidget);
    await h.close();
  });

  testWidgets('leaving the tour makes the piece ready, for good', (t) async {
    final h = PlayerHarness(t);
    await h.open(stored: _secondPiece);
    await h.tap('tour-skip');
    expect(find.byType(TourStep), findsNothing);
    expect(h.data.armed, isTrue);
    expect(h.prefs.store[CoachHint.playerTour.prefsKey], 'true');
    await h.close();
  });

  testWidgets('a player who saw the former tour is not walked again', (
    t,
  ) async {
    final h = PlayerHarness(t);
    await h.open();
    expect(find.byType(TourStep), findsNothing);
    expect(h.data.armed, isTrue);
    await h.close();
  });

  testWidgets('drums have their own words, on a phone too', (t) async {
    final h = PlayerHarness(t);
    await h.open(
      stored: _secondPiece,
      document: sampleDrumDocument(),
      size: const Size(844, 390),
    );
    await h.tap('tour-next');
    await h.tap('tour-next');
    expect(step(t).text, startsWith('The stage, the cascade or the score'));
    await h.tap('tour-next');
    expect(step(t).text, startsWith('The pieces to practise'));
    expect(t.takeException(), isNull);
    await h.close();
  });
}
