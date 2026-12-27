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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/drums_offer_dialog.dart';
import 'package:music/screens/onboarding/first_launch_screen.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/state/app_locale.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/services/preferences_service.dart';
import '../../support/auth_fakes.dart';
import '../../support/auth_harness.dart';
import '../../support/localized.dart';

/// A screen, and what is done on it before the picture.
typedef Shot = (
  Widget Function(ProviderContainer c),
  Future<void> Function(WidgetTester t)?,
);

/// The first launch, named after its drawings (`Refonte-<name>-*`).
/// `sans-batterie` has no drawing: the first page while the drums are hidden.
void main() {
  setUpAll(() => WidgetsApp.debugAllowBannerOverride = false);
  final shots = <String, Shot>{
    'premier-lancement': ((_) => const FirstLaunchScreen(), null),
    'premier-morceau': (
      (_) => const FirstLaunchScreen(),
      (t) => t.tap(find.byKey(const Key('first-launch-piano'))),
    ),
    'premier-morceau-batterie': (
      (_) => const FirstLaunchScreen(),
      (t) => t.tap(find.byKey(const Key('first-launch-drums'))),
    ),
    'instrument-propose': (
      (_) => const RedesignTheme(child: Scaffold(body: DrumsOfferDialog())),
      null,
    ),
    'sans-batterie': ((_) => const FirstLaunchScreen(), null),
  };
  const formats = {
    'mobile': (Size(956, 440), TargetPlatform.iOS),
    'ordinateur': (Size(1440, 900), TargetPlatform.macOS),
  };
  for (final MapEntry(key: name, value: (build, act)) in shots.entries) {
    for (final MapEntry(key: format, value: (size, platform))
        in formats.entries) {
      final light = format == 'ordinateur';
      final file = '$name${light ? '-clair' : ''}-$format';
      testWidgets(file, variant: TargetPlatformVariant.only(platform), (
        t,
      ) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        if (format == 'mobile') {
          t.view
            ..padding = const FakeViewPadding(left: 62, right: 62, bottom: 21)
            ..viewPadding = const FakeViewPadding(
              left: 62,
              right: 62,
              bottom: 21,
            );
        }
        t.platformDispatcher.platformBrightnessTestValue = light
            ? Brightness.light
            : Brightness.dark;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        final c = ProviderContainer(
          overrides: [
            ...authOverrides(oidc: FakeOidcTokenSource()),
            drumsEnabledProvider.overrideWithValue(name != 'sans-batterie'),
            deviceLocaleProvider.overrideWithValue(const Locale('fr')),
          ],
        );
        addTearDown(c.dispose);
        final prefs = c.read(preferencesServiceProvider);
        await prefs.setString('app_language', 'fr');
        await t.pumpWidget(
          UncontrolledProviderScope(
            container: c,
            child: localizedApp(
              Builder(builder: (_) => build(c)),
              locale: const Locale('fr'),
            ),
          ),
        );
        await t.pumpAndSettle();
        if (act != null) await act(t);
        await t.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/$file.png'),
        );
      });
    }
  }
}
