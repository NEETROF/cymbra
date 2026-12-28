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
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/theme/redesign_theme.dart';

import '../support/prefs_fakes.dart';

class _BrokenPreferences extends FakePreferencesService {
  @override
  Future<String?> getString(String key) => Future.error('no storage');

  @override
  Future<void> setString(String key, String value) => Future.error('full');
}

void main() {
  ProviderContainer launch(PreferencesService prefs) {
    final container = ProviderContainer(
      overrides: [preferencesServiceProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.read(appThemeChoiceNotifierProvider);
    return container;
  }

  AppThemeChoice choiceOf(ProviderContainer container) =>
      container.read(appThemeChoiceNotifierProvider);

  test('follows the device by default', () async {
    final container = launch(FakePreferencesService());
    await pumpEventQueue();
    expect(choiceOf(container), AppThemeChoice.device);
    for (final device in Brightness.values) {
      expect(AppThemeChoice.device.resolve(device), device);
      expect(AppThemeChoice.dark.resolve(device), Brightness.dark);
      expect(AppThemeChoice.light.resolve(device), Brightness.light);
    }
  });

  test('a choice applies at once and survives a restart', () async {
    final prefs = FakePreferencesService();
    final container = launch(prefs);
    final saved = container
        .read(appThemeChoiceNotifierProvider.notifier)
        .select(AppThemeChoice.dark);
    expect(choiceOf(container), AppThemeChoice.dark);
    await saved;

    final restarted = launch(prefs);
    await pumpEventQueue();
    expect(choiceOf(restarted), AppThemeChoice.dark);
  });

  test('a slow restore does not undo a choice just made', () async {
    final container = launch(FakePreferencesService({'app_theme': 'light'}));
    await container
        .read(appThemeChoiceNotifierProvider.notifier)
        .select(AppThemeChoice.dark);
    await pumpEventQueue();
    expect(choiceOf(container), AppThemeChoice.dark);
  });

  test('an unknown value or a broken storage follows the device', () async {
    final unknown = launch(FakePreferencesService({'app_theme': 'sepia'}));
    final broken = launch(_BrokenPreferences());
    await pumpEventQueue();
    expect(choiceOf(unknown), AppThemeChoice.device);
    expect(choiceOf(broken), AppThemeChoice.device);
    await broken
        .read(appThemeChoiceNotifierProvider.notifier)
        .select(AppThemeChoice.light);
    expect(choiceOf(broken), AppThemeChoice.light);
  });

  testWidgets('a redesigned screen follows the device, then the choice', (
    tester,
  ) async {
    final container = launch(FakePreferencesService());
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    late CymbraTokens seen;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: RedesignTheme(
            child: Builder(
              builder: (context) {
                seen = context.tokens;
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(seen.brightness, Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(seen.brightness, Brightness.light);

    await container
        .read(appThemeChoiceNotifierProvider.notifier)
        .select(AppThemeChoice.dark);
    await tester.pumpAndSettle();
    expect(seen.brightness, Brightness.dark);
  });

  for (final (choice, screen, icons) in const [
    ('light', Brightness.light, Brightness.dark),
    ('dark', Brightness.dark, Brightness.light),
  ]) {
    testWidgets('the clock of the device is readable over a $choice screen', (
      tester,
    ) async {
      final prefs = FakePreferencesService();
      final container = launch(prefs);
      container
          .read(appThemeChoiceNotifierProvider.notifier)
          .select(AppThemeChoice.values.byName(choice));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: RedesignTheme(child: Scaffold(body: SizedBox.expand())),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final bar = SystemChrome.latestStyle!;
      expect(bar.statusBarBrightness, screen);
      expect(bar.statusBarIconBrightness, icons);
    });
  }
}
