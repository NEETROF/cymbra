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

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// One picture of a screen: a format of the drawings, in one theme.
class Shot {
  const Shot(this.format, this.size, {required this.light, this.platform});

  final String format;
  final Size size;
  final bool light;
  final TargetPlatform? platform;

  /// The end of the name of its drawing.
  String get suffix => light ? 'clair-$format' : format;

  /// Runs [body] as on the device of this format.
  Future<void> on(Future<void> Function() body) async {
    debugDefaultTargetPlatformOverride = platform;
    debugDisableShadows = false;
    try {
      await body();
    } finally {
      debugDefaultTargetPlatformOverride = null;
      debugDisableShadows = true;
    }
  }
}

/// The part of a drawn phone right of the menu, without the room of the camera
/// at the other end; and of a drawn computer.
const drawnPhone = Size(766, 440);
const drawnComputer = Size(1224, 900);

/// A whole device of the drawings, with the parts its system keeps.
const _wholePhone = Size(956, 440);
const _wholeTablet = Size(1376, 1032);
const _wholeComputer = Size(1440, 900);

/// The formats of a page without the menu.
List<Shot> wholeShots({bool phone = true}) => [
  for (final shot in shots(
    phone: _wholePhone,
    tablet: _wholeTablet,
    computer: _wholeComputer,
  ))
    if (phone || shot.format != 'mobile') shot,
];

/// The formats of a page right of the menu, which is not there.
List<Shot> contentShots({bool phone = true}) => [
  for (final shot in shots(
    phone: drawnPhone,
    tablet: const Size(1176, 1032),
    computer: drawnComputer,
  ))
    if (phone || shot.format != 'mobile') shot,
];

/// Makes [tester] the part of a device right of the menu.
void setContent(WidgetTester tester, Shot shot) {
  final padding = FakeViewPadding(top: shot.format == 'tablette' ? 32 : 0);
  tester.view
    ..physicalSize = shot.size
    ..devicePixelRatio = 1
    ..padding = padding
    ..viewPadding = padding;
  tester.platformDispatcher.platformBrightnessTestValue = shot.light
      ? Brightness.light
      : Brightness.dark;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// Makes [tester] a whole device: its margins and its theme. The size is left
/// to the harness of the screen.
void setDevice(WidgetTester tester, Shot shot) {
  final padding = switch (shot.format) {
    'mobile' => const FakeViewPadding(left: 62, right: 62, bottom: 21),
    'tablette' => const FakeViewPadding(top: 32, bottom: 20),
    _ => FakeViewPadding.zero,
  };
  tester.view
    ..padding = padding
    ..viewPadding = padding;
  tester.platformDispatcher.platformBrightnessTestValue = shot.light
      ? Brightness.light
      : Brightness.dark;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// The two pictures kept in the repository: a dark phone and a light tablet.
/// With `ALL_SHOTS=1` in the environment, every format in both themes, to be
/// compared with the drawings and not kept.
List<Shot> shots({required Size phone, required Size tablet, Size? computer}) {
  final all = Platform.environment['ALL_SHOTS'] == '1';
  return [
    Shot('mobile', phone, light: false),
    Shot('tablette', tablet, light: true),
    if (all) ...[
      Shot('mobile', phone, light: true),
      Shot('tablette', tablet, light: false),
      if (computer != null)
        for (final light in [false, true])
          Shot(
            'ordinateur',
            computer,
            light: light,
            platform: TargetPlatform.macOS,
          ),
    ],
  ];
}

/// Compares the screen with its picture.
Future<void> expectShot(String file) =>
    expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$file.png'));
