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
import 'package:mockito/mockito.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/contributed_scores.dart';
import 'package:music/state/imported_soundfonts.dart'
    show libraryQuotaCueProvider;
import 'package:music/state/session_notifier.dart';
import 'package:music/widgets/library_listeners.dart';

import '../state/contributed_scores_test.mocks.dart';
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

  testWidgets('a first read that fails is left to the screen, an action that '
      'fails is said', (tester) async {
    final uploads = MockScoreUploadService();
    when(uploads.listMyScores()).thenThrow(StateError('offline'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...authOverrides(),
          canUseOnlineServicesProvider.overrideWithValue(true),
          scoreUploadServiceProvider.overrideWithValue(uploads),
        ],
        child: localizedApp(
          const Scaffold(body: LibraryListeners(child: SizedBox())),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LibraryListeners)),
    );
    expect(container.read(myUploadsProvider).hasError, isTrue);
    expect(find.byType(SnackBar), findsNothing);

    when(uploads.deleteScore(any)).thenThrow(StateError('offline'));
    await container.read(myUploadsProvider.notifier).delete('a');
    await tester.pump();
    expect(find.byType(SnackBar), findsOneWidget);
    // The message leaves by itself.
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });
}
