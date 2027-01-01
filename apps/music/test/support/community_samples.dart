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
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/global_leaderboard_service.dart';
import 'package:music/services/legal_links.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/state/global_leaderboard.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/session_notifier.dart';

import 'global_leaderboard_fakes.dart';
import 'localized.dart';
import 'music_data_fakes.dart';

/// The screens the redesign is drawn for: size, platform, safe areas.
enum DrawnFormat {
  phone(Size(956, 440), TargetPlatform.iOS, FakeViewPadding(right: 62)),
  tablet(Size(1376, 1032), TargetPlatform.iOS, FakeViewPadding(top: 24)),
  desktop(Size(1440, 900), TargetPlatform.macOS, FakeViewPadding.zero);

  const DrawnFormat(this.size, this.platform, this.padding);
  final Size size;
  final TargetPlatform platform;
  final FakeViewPadding padding;

  void applyTo(WidgetTester tester) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = padding
      ..viewPadding = padding;
    addTearDown(tester.view.reset);
  }
}

GlobalLeaderboard sampleBoard(
  List<(String?, double, int)> players, {
  (int, double)? own,
  int total = 212,
  String seasonId = '2026-12-02',
}) => GlobalLeaderboard(
  seasonId: seasonId,
  total: total,
  own: own == null
      ? null
      : globalEntry(rank: own.$1, userId: 'me', score: own.$2),
  entries: [
    for (final (index, (name, score, pieces)) in players.indexed)
      GlobalLeaderboardEntry(
        rank: index + 1,
        userId: 'player-${index + 1}',
        handle: name,
        displayName: null,
        score: score,
        contributingPieces: pieces,
        reachedAtMs: 1,
      ),
  ],
);

/// The season as drawn in `Refonte-classements-saison-*`.
final drawnSeason = sampleBoard(
  const [
    ('Mirabelle', 24.6, 21),
    ('Noam', 23.9, 20),
    ('Inès', 22.4, 18),
    ('Tom', 21.8, 19),
    ('Pianissimo', 21.1, 16),
    ('Jeanne', 20.7, 15),
    ('Karim', 19.9, 18),
    ('Lou', 19.2, 14),
    (null, 18.8, 13),
    ('Clara', 18.1, 16),
    ('Hugo', 17.6, 12),
    ('Maya', 17.3, 14),
  ],
  own: (34, 9.4),
);

const drawnSeasons = GlobalSeasons(
  currentSeasonId: '2026-12-02',
  pastSeasonIds: ['2026-11-02', '2026-10-03', '2026-09-03', '2026-08-04'],
);

/// Records what the app asks the device to open.
class RecordingLinkLauncher implements LegalLinkLauncher {
  final List<Uri> opened = [];

  @override
  Future<void> open(Uri url) async => opened.add(url);
}

class FixedThemeChoice extends AppThemeChoiceNotifier {
  FixedThemeChoice(this._choice);
  final AppThemeChoice _choice;

  @override
  AppThemeChoice build() => _choice;
}

/// A signed-in player at the date of the drawings, unless told otherwise.
ProviderContainer communityContainer(
  FakeGlobalLeaderboardService service, {
  bool signedIn = true,
  bool invite = true,
  AppInstrument instrument = AppInstrument.keyboard,
  Brightness brightness = Brightness.dark,
  LegalLinkLauncher? launcher,
  List<Override> overrides = const [],
}) {
  final container = ProviderContainer(
    overrides: [
      globalLeaderboardServiceProvider.overrideWithValue(service),
      connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
      canUseOnlineServicesProvider.overrideWithValue(signedIn),
      currentUserIdProvider.overrideWithValue(signedIn ? 'me' : null),
      communityInviteEnabledProvider.overrideWithValue(invite),
      effectiveInstrumentContextProvider.overrideWith((ref) => instrument),
      nowFnProvider.overrideWithValue(() => DateTime.utc(2026, 12, 23, 10)),
      legalLinkLauncherProvider.overrideWithValue(
        launcher ?? RecordingLinkLauncher(),
      ),
      appThemeChoiceNotifierProvider.overrideWith(
        () => FixedThemeChoice(
          brightness == Brightness.dark
              ? AppThemeChoice.dark
              : AppThemeChoice.light,
        ),
      ),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Widget inContainer(
  ProviderContainer container,
  Widget child, {
  Locale locale = const Locale('en'),
}) => UncontrolledProviderScope(
  container: container,
  child: localizedApp(child, locale: locale),
);

FakeGlobalLeaderboardService serviceWith(
  GlobalLeaderboard? board, {
  GlobalSeasons seasons = drawnSeasons,
  String seasonId = '',
  LeaderboardMode mode = LeaderboardMode.tempo,
}) => FakeGlobalLeaderboardService(
  seasons: seasons,
  boards: {FakeGlobalLeaderboardService.key(mode, seasonId): ?board},
);
