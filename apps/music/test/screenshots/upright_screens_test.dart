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

/// The screens of a small tablet held upright, to be compared with the drawings
/// `Refonte-partitions-debout-*` and `Refonte-aide-profil-debout-*`, which show
/// four screens each. The menu is not drawn, its room is left empty. Refresh with
///   flutter test --tags golden test/screenshots/upright_screens_test.dart \
///     --update-goldens
/// and with `ALL_SHOTS=1` for both themes.
@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/state/app_theme_choice.dart';

import '../support/localized.dart';
import '../support/screen_shots.dart';
import '../support/upright_scenes.dart';

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  final all = Platform.environment['ALL_SHOTS'] == '1';
  for (final MapEntry(key: name, value: scene) in uprightScenes.entries) {
    for (final theme in [AppThemeChoice.light, if (all) AppThemeChoice.dark]) {
      final file = 'debout-$name-${theme.name}';
      testWidgets(file, (tester) async {
        roomOfTheMenu = scene.menu ? roomOfTheDrawnMenu : 0;
        addTearDown(() => roomOfTheMenu = 0);
        const edges = FakeViewPadding(top: 24, bottom: 20);
        tester.view
          ..physicalSize = uprightWindow
          ..devicePixelRatio = 1
          ..padding = edges
          ..viewPadding = edges;
        tester.platformDispatcher.platformBrightnessTestValue =
            theme == AppThemeChoice.light ? Brightness.light : Brightness.dark;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        debugDisableShadows = false;
        try {
          await scene.draw(tester, theme, const Locale('fr'));
          await expectShot(file);
        } finally {
          debugDisableShadows = true;
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 10));
      });
    }
  }
}
