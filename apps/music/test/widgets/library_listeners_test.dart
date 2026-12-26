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
import 'package:music/state/imported_soundfonts.dart'
    show libraryQuotaCueProvider;
import 'package:music/widgets/library_listeners.dart';

import '../support/auth_harness.dart';
import '../support/localized.dart';

void main() {
  testWidgets('a full sound library is said, without any offer', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...authOverrides()],
        child: localizedApp(
          const Scaffold(body: LibraryListeners(child: SizedBox())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    ProviderScope.containerOf(
      tester.element(find.byType(LibraryListeners)),
    ).read(libraryQuotaCueProvider.notifier).bump();
    await tester.pumpAndSettle();
    expect(find.textContaining('Your library is full'), findsOneWidget);
    expect(find.byType(SnackBarAction), findsNothing);
  });
}
