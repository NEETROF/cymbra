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

import '../state/app_theme_choice.dart';
import 'app_theme.dart';
import 'cymbra_metrics.dart';
import 'cymbra_tokens.dart';

/// Gives [child] the redesigned look, in the theme the player chose.
///
/// Transitional (change: restyle-music-app, decision 5): `MaterialApp` keeps
/// the former theme, and each screen is wrapped in this widget when it is
/// redesigned, so a screen not redesigned yet never mixes the two looks. When
/// the last one is done, `MaterialApp` takes this theme and the widget goes.
class RedesignTheme extends ConsumerWidget {
  const RedesignTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = ref
        .watch(appThemeChoiceNotifierProvider)
        .resolve(MediaQuery.platformBrightnessOf(context));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _systemBar(brightness),
      child: Theme(
        data: redesignThemeData(brightness, context.metrics),
        child: child,
      ),
    );
  }
}

/// The clock and the battery of the device, readable over a screen of
/// [brightness]: iOS is told how bright the screen is, Android which icons to
/// draw.
SystemUiOverlayStyle _systemBar(Brightness brightness) => SystemUiOverlayStyle(
  statusBarBrightness: brightness,
  statusBarIconBrightness: switch (brightness) {
    Brightness.dark => Brightness.light,
    Brightness.light => Brightness.dark,
  },
);

final _built = <(Brightness, CymbraMetrics), ThemeData>{};

/// The theme for [brightness], built once per format.
ThemeData redesignThemeData(Brightness brightness, CymbraMetrics metrics) =>
    _built[(brightness, metrics)] ??= buildAppTheme(switch (brightness) {
      Brightness.dark => CymbraTokens.dark,
      Brightness.light => CymbraTokens.light,
    }, metrics);
