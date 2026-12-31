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
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

import '../support/sample_home.dart';

final _states = <(String, Widget)>[
  ('waiting', sampleWaitingHome()),
  ('piano_path_done', sampleHome(drums: false, pathDone: true)),
  ('piano_session_done', sampleHome(drums: false, sessionDone: true)),
  ('piano_reminder', sampleHome(drums: false, reminder: sampleReminder())),
  for (final drums in [false, true])
    for (final (state, view) in [
      ('', sampleHome(drums: drums)),
      ('_offline', sampleHome(drums: drums, offline: true)),
      ('_none_here', sampleHome(drums: drums, offline: true, onDevice: false)),
      ('_partial', sampleHome(drums: drums, partial: true)),
      ('_long', sampleHome(drums: drums, long: true)),
      ('_free', sampleHome(drums: drums, places: 2)),
      ('_one', sampleHome(drums: drums, places: 1)),
      ('_none', sampleHome(drums: drums, places: 0)),
      ('_first', sampleFirstDay(drums: drums)),
      ('_first_guest', sampleFirstDay(drums: drums, guest: true)),
      ('_first_offline', sampleFirstDay(drums: drums, offline: true)),
      if (drums) ...[
        ('_unplugged', sampleHome(drums: drums, connected: false)),
        ('_first_unplugged', sampleFirstDay(drums: drums, connected: false)),
      ],
    ])
      ('${drums ? 'drums' : 'piano'}$state', view),
];

/// The home beside the space of the rail, in the three drawn formats and both
/// themes. Refresh on macOS with
/// `flutter test --tags golden --update-goldens test/components`.
void main() {
  const formats = {
    'phone': (Size(820, 440), 62.0, 0.0, TargetPlatform.iOS),
    'tablet': (Size(1176, 1032), 0.0, 32.0, TargetPlatform.iOS),
    'desktop': (Size(1224, 900), 0.0, 0.0, TargetPlatform.macOS),
  };
  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: format) in formats.entries) {
      for (final (state, view) in _states) {
        testWidgets(
          '$state, ${brightness.name}, $name',
          tags: 'golden',
          variant: TargetPlatformVariant.only(format.$4),
          (tester) async {
            final (size, right, top, _) = format;
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = 1
              ..padding = FakeViewPadding(right: right, top: top);
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  communityInviteEnabledProvider.overrideWithValue(true),
                ],
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  locale: const Locale('fr'),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  theme: redesignThemeData(
                    brightness,
                    name == 'phone' ? CymbraMetrics.phone : CymbraMetrics.large,
                  ),
                  home: RepaintBoundary(child: Scaffold(body: view)),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await expectLater(
              find
                  .ancestor(
                    of: find.byWidget(view),
                    matching: find.byType(Scaffold),
                  )
                  .first,
              matchesGoldenFile(
                'goldens/home_${brightness.name}_${name}_$state.png',
              ),
            );
          },
        );
      }
    }
  }
}
