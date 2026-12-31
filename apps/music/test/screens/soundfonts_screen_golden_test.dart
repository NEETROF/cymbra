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
import 'package:music/screens/soundfonts_screen.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/sound_audition.dart';

import '../support/localized.dart';
import '../support/sounds_scene.dart';

/// Golden images of the Sounds screen, named after their drawing in
/// `design/music`. The menu on the left belongs to the shell: its room is left
/// empty. Tagged `golden`: refresh on macOS with
/// `flutter test --tags golden --update-goldens test/screens/soundfonts_screen_golden_test.dart`.
void main() {
  setUp(() => WidgetsApp.debugAllowBannerOverride = false);
  tearDown(() => WidgetsApp.debugAllowBannerOverride = true);

  // Size, width of the menu, margins of the device.
  const formats = {
    'mobile': (
      Size(956, 440),
      136.0,
      EdgeInsets.only(right: 62),
      TargetPlatform.iOS,
    ),
    'tablette': (
      Size(1376, 1032),
      200.0,
      EdgeInsets.only(top: 32),
      TargetPlatform.iOS,
    ),
    'ordinateur': (
      Size(1440, 900),
      216.0,
      EdgeInsets.zero,
      TargetPlatform.macOS,
    ),
  };
  final drawings =
      <String, (SoundsScene Function(bool phone), List<int>, RegExp?)>{
        'sons': ((_) => SoundsScene.drawnPianos(), const [60, 64, 67], null),
        'sons-debloquer': (
          (_) => SoundsScene.drawnPianos(),
          const <int>[],
          RegExp('80 points'),
        ),
        'batterie-sons': ((_) => SoundsScene.drawnKits(), const [38], null),
        'sons-offerts': (
          (_) => SoundsScene.drawnPianos().allOpen(),
          const [60, 64, 67],
          null,
        ),
        'batterie-sons-offerts': (
          (_) => SoundsScene.drawnKits().allOpen(),
          const [38],
          null,
        ),
        'sons-modeles': (
          (phone) =>
              SoundsScene.catalogue(AppInstrument.keyboard, phone: phone),
          const [60, 64, 67],
          null,
        ),
        'batterie-sons-modeles': (
          (phone) => SoundsScene.catalogue(AppInstrument.drums, phone: phone),
          const [38],
          null,
        ),
      };

  for (final MapEntry(key: drawing, value: state) in drawings.entries) {
    for (final MapEntry(key: format, value: shape) in formats.entries) {
      for (final brightness in Brightness.values) {
        final theme = brightness == Brightness.light ? '-clair' : '';
        final name = '$drawing$theme-$format';
        testWidgets(
          name,
          tags: 'golden',
          variant: TargetPlatformVariant.only(shape.$4),
          (tester) async {
            final (size, menu, margins, _) = shape;
            final (scene, pressed, opened) = state;
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = 1;
            tester.platformDispatcher.platformBrightnessTestValue = brightness;
            addTearDown(tester.view.reset);
            addTearDown(tester.platformDispatcher.clearAllTestValues);
            await tester.pumpWidget(
              ProviderScope(
                overrides: scene(format == 'mobile').overrides,
                child: localizedApp(
                  Builder(
                    builder: (context) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(padding: margins),
                      child: Row(
                        children: [
                          SizedBox(width: menu),
                          const Expanded(child: SoundFontsScreen()),
                        ],
                      ),
                    ),
                  ),
                  locale: const Locale('fr'),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final audition = ProviderScope.containerOf(
              tester.element(find.byType(SoundFontsScreen)),
            ).read(soundAuditionProvider.notifier);
            for (final key in pressed) {
              await audition.press(key);
            }
            if (opened != null) {
              await tester.tap(find.textContaining(opened).first);
            }
            await tester.pumpAndSettle();
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('goldens/$name.png'),
            );
          },
        );
      }
    }
  }
}
