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

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/full_page.dart';
import 'package:music/components/outcome_page.dart';
import 'package:music/components/page_frame.dart';
import 'package:music/theme/redesign_theme.dart';

import '../support/localized.dart';

/// The drawings put the title of every page, and the buttons of the microphone
/// pages, at the same place of the window.
void main() {
  const formats = [
    (TargetPlatform.iOS, Size(956, 440), 0.0, 36.0, null),
    (TargetPlatform.iOS, Size(1376, 1032), 32.0, 78.0, 980.0),
    (TargetPlatform.macOS, Size(1440, 900), 0.0, 54.0, null),
  ];
  for (final (platform, size, top, centre, foot) in formats) {
    Future<void> pump(WidgetTester t, Widget page) async {
      debugDefaultTargetPlatformOverride = platform;
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1
        ..padding = FakeViewPadding(top: top, bottom: top == 0 ? 0 : 20);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ProviderScope(child: localizedApp(RedesignTheme(child: page))),
      );
      await t.pumpAndSettle();
    }

    for (final contentTop in [null, 62.0]) {
      testWidgets('title at $centre, content at $contentTop ($size)', (
        t,
      ) async {
        await pump(
          t,
          PageFrame(
            title: 'Help',
            contentTop: contentTop,
            child: const SizedBox(),
          ),
        );
        expect(t.getCenter(find.text('Help')).dy, moreOrLessEquals(centre));
        debugDefaultTargetPlatformOverride = null;
      });
    }

    if (foot != null) {
      testWidgets('the buttons of an outcome end at $foot ($size)', (t) async {
        await pump(
          t,
          FullPage(
            title: 'Microphone',
            child: OutcomePage(
              title: 'Ready',
              text: '',
              main: (label: 'Play', onPressed: () {}),
              child: const SizedBox(),
            ),
          ),
        );
        final button = t.getRect(find.byKey(const Key('outcome-main')));
        expect(button.bottom, foot);
        expect(button.height, 60);
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}
