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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/badges_screen.dart';
import 'package:music/screens/points_screen.dart';
import 'package:music/screens/profile_screen.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/kept_profile.dart';
import 'package:music/state/kept_profile_store.dart';
import 'package:music/state/sync_line.dart';
import 'package:music/widgets/streak_sheet.dart';

import '../support/localized.dart';
import '../support/profile_fixture.dart';
import '../support/profile_scope.dart';

/// The profile and its pages with the player of the drawings, in the three
/// formats and both themes. The menu beside them is not drawn: its room is left
/// out of the window. Refresh on macOS with
/// `flutter test --tags golden --update-goldens test/screens`.
class _DrawnLine extends SyncLine {
  _DrawnLine(this._line);
  final SyncLineState _line;

  @override
  SyncLineState build() => _line;
}

/// Read yesterday at 18:40.
class _DrawnKept extends ShownKeptProfile {
  @override
  KeptProfile build() => drawnKept(
    DateTime(drawnNow.year, drawnNow.month, drawnNow.day - 1, 18, 40),
  );
}

void main() {
  // The size of each drawing without the menu, and the edges of its screen.
  const formats = {
    'phone': (
      Size(822, 440),
      TargetPlatform.iOS,
      FakeViewPadding(right: 62, bottom: 21),
    ),
    'tablet': (
      Size(1176, 1032),
      TargetPlatform.iOS,
      FakeViewPadding(top: 32, bottom: 20),
    ),
    'desktop': (Size(1224, 900), TargetPlatform.macOS, FakeViewPadding.zero),
  };
  const pages = {
    'profile': ProfileScreen(),
    'badges': BadgesScreen(),
    'points': PointsScreen(),
    'streak': StreakSheet(),
  };
  // `Refonte-profil-synchro-*`: what is still to send.
  const lines = <String, SyncLineState>{
    'profile_sync_waiting': (phase: SyncPhase.waiting, count: 3),
    'profile_sync_sending': (phase: SyncPhase.sending, count: 3),
    'profile_sync_done': (phase: SyncPhase.done, count: 0),
    'profile_sync_offline': (phase: SyncPhase.offline, count: 3),
    'profile_sync_failed': (phase: SyncPhase.failed, count: 3),
    'profile_kept': (phase: SyncPhase.hidden, count: 0),
    'profile_kept_waiting': (phase: SyncPhase.offline, count: 3),
  };
  for (final MapEntry(key: format, value: (size, platform, padding))
      in formats.entries) {
    for (final theme in [AppThemeChoice.dark, AppThemeChoice.light]) {
      for (final MapEntry(key: name, value: page) in {
        ...pages,
        for (final name in lines.keys) name: const ProfileScreen(),
      }.entries) {
        testWidgets(
          '$name, ${theme.name}, $format',
          tags: 'golden',
          variant: TargetPlatformVariant.only(platform),
          (tester) async {
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = 1
              ..padding = padding;
            addTearDown(tester.view.reset);
            final container = ProviderContainer(
              overrides: [
                ...profileOverrides(
                  theme: theme,
                  streak: name == 'streak'
                      ? FakeStreakService(drawnStoppedStreak)
                      : null,
                  activity: drawnActivity(today: name != 'streak'),
                ),
                if (lines[name] case final line?)
                  syncLineProvider.overrideWith(() => _DrawnLine(line)),
                if (name.startsWith('profile_kept'))
                  shownKeptProfileProvider.overrideWith(_DrawnKept.new),
              ],
            );
            addTearDown(container.dispose);
            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: localizedApp(
                  Builder(
                    builder: (context) => name == 'streak'
                        ? Center(
                            child: TextButton(
                              onPressed: () => showStreakSheet(context),
                              child: const Text('open'),
                            ),
                          )
                        : page,
                  ),
                  locale: const Locale('fr'),
                ),
              ),
            );
            await tester.pumpAndSettle();
            if (name == 'streak') {
              await tester.tap(find.text('open'));
              await tester.pumpAndSettle();
            }
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('goldens/${name}_${theme.name}_$format.png'),
            );
          },
        );
      }
    }
  }
}
