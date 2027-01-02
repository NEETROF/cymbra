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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations_en.dart';
import 'package:music/screens/settings_screen.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/daily_session_service.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/state/course_completion_notifier.dart';
import 'package:music/state/play_sync_notifier.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/session_state.dart';
import 'package:music/state/sign_out.dart';
import 'package:music/state/sync_line.dart';
import 'package:music/state/sync_retry.dart';

import '../support/settings_harness.dart';
import '../support/course_progress_fake.dart';
import '../support/daily_session_fakes.dart';
import '../support/music_data_fakes.dart';
import '../support/retry_fakes.dart';

final _l10n = AppLocalizationsEn();

class _Network extends SteadyNetwork {
  bool online = true;
  @override
  Future<bool> isOnline() async => online;
}

/// A server that keeps the app waiting until [release].
class _SlowProgress extends FakeCourseProgress {
  Completer<void>? held;
  @override
  Future<List<CourseProgressRecord>> progress() async {
    await held?.future;
    return super.progress();
  }
}

void main() {
  late _SlowProgress lessons;
  late _Network network;

  /// The settings, with a lesson the server does not have.
  Future<ProviderContainer> open(WidgetTester tester) async {
    lessons = _SlowProgress()..error = 'no answer';
    network = _Network();
    final c = await pumpAccountPage(
      tester,
      const SettingsScreen(),
      overrides: [
        courseProgressServiceProvider.overrideWithValue(lessons),
        dailySessionServiceProvider.overrideWithValue(FakeDailySessionServer()),
        playSyncServiceProvider.overrideWithValue(NothingPlayed()),
        connectivityServiceProvider.overrideWithValue(network),
        retrySchedulerFactoryProvider.overrideWithValue(HandRetryScheduler.new),
        playRetrySchedulerProvider.overrideWithValue(HandRetryScheduler()),
      ],
    );
    c.listen(unsentCountProvider, (_, _) {});
    await tester.pumpAndSettle();
    await c.read(courseCompletionProvider.notifier).markCompleted('l1');
    await tester.pump();
    expect(c.read(unsentCountProvider), 1);
    return c;
  }

  Future<void> ask(WidgetTester tester) async {
    final row = find.byKey(const Key('settings-signout'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  bool signedIn(ProviderContainer c) =>
      c.read(sessionNotifierProvider) is SessionAuthenticated;

  testWidgets('sends what is left, then signs out by itself', (tester) async {
    final c = await open(tester);
    lessons.error = null;
    await ask(tester);
    expect(find.text(_l10n.signOutSendingTitle), findsOneWidget);
    expect(signedIn(c), isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(lessons.recorded, ['l1']);
    expect(signedIn(c), isFalse);
    expect(find.byType(SettingsScreen), findsNothing);
  });

  testWidgets('stays signed in when given up while it is sent', (tester) async {
    final c = await open(tester);
    lessons
      ..error = null
      ..held = Completer();
    await ask(tester);
    await tester.tap(find.byKey(const Key('signout-stay')));
    await tester.pumpAndSettle();
    lessons.held!.complete();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(signedIn(c), isTrue);
    expect(find.text(_l10n.signOutSendingTitle), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('a server that does not answer: again, or leave', (tester) async {
    final c = await open(tester);
    lessons.held = Completer();
    await ask(tester);
    await tester.pump(SignOut.patience);
    await tester.pumpAndSettle();
    expect(find.text(_l10n.signOutFailedBody(1)), findsOneWidget);
    await tester.tap(find.byKey(const Key('signout-retry')));
    await tester.pump();
    await tester.pump();
    expect(find.text(_l10n.signOutSendingTitle), findsOneWidget);
    await tester.pump(SignOut.patience);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('signout-anyway')));
    await tester.pumpAndSettle();
    expect(signedIn(c), isFalse);
    lessons.held!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('without network it is said at once, and the cross stays', (
    tester,
  ) async {
    final c = await open(tester);
    network.online = false;
    await ask(tester);
    expect(find.text(_l10n.signOutOfflineBody(1)), findsOneWidget);
    await tester.tap(find.byTooltip(_l10n.soundsClose));
    await tester.pumpAndSettle();
    expect(signedIn(c), isTrue);
    expect(c.read(signOutProvider).step, SignOutStep.idle);
  });
}
