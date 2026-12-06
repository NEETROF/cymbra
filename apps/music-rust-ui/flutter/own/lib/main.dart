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

/// The Flutter app at the nsh prototype's scope (see README.md): the library of
/// bundled scores and the player, nothing else. It is the app's `main` with
/// what the prototype does not have taken out — no flags, accounts, purchases,
/// notifications, usage tracking, onboarding or translations.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/gen/app_localizations.dart';
import 'screens/library_screen.dart';
import 'services/audio_service.dart';
import 'src/rust/frb_generated.dart';
import 'theme/cymbra_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Landscape, as the app: its player is laid out for it.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await RustLib.init();

  final container = ProviderContainer();
  // The piano is read while the library is being looked at, as in the app.
  unawaited(container.read(audioServiceProvider).init());

  runApp(
    UncontrolledProviderScope(container: container, child: const TwinApp()),
  );
}

class TwinApp extends StatelessWidget {
  const TwinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Music twin',
      debugShowCheckedModeBanner: false,
      theme: buildCymbraTheme(),
      // English only, like the prototype.
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: const [Locale('en')],
      home: const LibraryScreen(),
    );
  }
}
