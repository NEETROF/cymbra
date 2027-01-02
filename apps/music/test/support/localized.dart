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
import 'package:music/l10n/gen/app_localizations.dart';

/// Room left at the start of the window for the menu, which is not drawn: the
/// screens that look at the whole window then find it as on a device.
double roomOfTheMenu = 0;

/// The width of the menu in the drawings.
const roomOfTheDrawnMenu = 200.0;

/// Wraps [home] in a `MaterialApp` configured with the app's localization
/// delegates so widgets that read `AppLocalizations` can be pumped in tests.
///
/// Defaults to English; pass [locale] to exercise a specific language.
MaterialApp localizedApp(Widget home, {Locale? locale}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: roomOfTheMenu == 0
      ? null
      : (_, child) => Padding(
          padding: EdgeInsets.only(left: roomOfTheMenu),
          child: child,
        ),
  home: home,
);
