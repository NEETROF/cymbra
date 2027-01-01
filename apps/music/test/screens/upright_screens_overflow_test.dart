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
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/state/app_theme_choice.dart';

import '../support/localized.dart';
import '../support/upright_scenes.dart';

/// A screen that overflows throws: each one of a small tablet held upright, in
/// every language, with large text.
void main() {
  for (final MapEntry(key: name, value: scene) in uprightScenes.entries) {
    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('$name fits with large text, $locale', (tester) async {
        roomOfTheMenu = scene.menu ? roomOfTheDrawnMenu : 0;
        addTearDown(() => roomOfTheMenu = 0);
        tester.view
          ..physicalSize = uprightWindow
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await scene.draw(tester, AppThemeChoice.light, locale);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 10));
      });
    }
  }
}
