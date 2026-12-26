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

import 'dart:ui' show Brightness;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/preferences_service.dart';

part 'app_theme_choice.g.dart';

/// What the player chose for the look of the app (change: restyle-music-app).
/// Independent of the paper / dark setting of the sheet music.
enum AppThemeChoice {
  /// Follow the device. The default.
  device,
  light,
  dark;

  Brightness resolve(Brightness device) => switch (this) {
    AppThemeChoice.device => device,
    AppThemeChoice.light => Brightness.light,
    AppThemeChoice.dark => Brightness.dark,
  };
}

/// The theme choice, remembered on the device. The control that changes it
/// belongs to the settings page.
@Riverpod(keepAlive: true)
class AppThemeChoiceNotifier extends _$AppThemeChoiceNotifier {
  static const String prefsKey = 'app_theme';

  /// Set by [select], so a slow restore never undoes a choice just made.
  bool _chosen = false;

  @override
  AppThemeChoice build() {
    _restore();
    return AppThemeChoice.device;
  }

  Future<void> _restore() async {
    try {
      final stored = await ref
          .read(preferencesServiceProvider)
          .getString(prefsKey);
      if (_chosen) return;
      state = AppThemeChoice.values.asNameMap()[stored] ?? state;
    } catch (_) {
      // Storage is best-effort: keep following the device.
    }
  }

  /// Applies [choice] at once, then remembers it.
  Future<void> select(AppThemeChoice choice) async {
    _chosen = true;
    state = choice;
    try {
      await ref
          .read(preferencesServiceProvider)
          .setString(prefsKey, choice.name);
    } catch (_) {
      // The choice still holds until the app closes.
    }
  }
}
