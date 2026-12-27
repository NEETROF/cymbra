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
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

import '../components/component_catalogue.dart';

/// The component catalogue in a window, in the theme of the computer:
/// `flutter run -t test/demo/component_catalogue_main.dart -d macos`.
void main() => runApp(
  ProviderScope(
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: redesignThemeData(Brightness.light, CymbraMetrics.large),
      darkTheme: redesignThemeData(Brightness.dark, CymbraMetrics.large),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('fr'),
      home: const ComponentCatalogue(),
    ),
  ),
);
