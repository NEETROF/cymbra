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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/state/play_sync_notifier.dart';
import 'package:music/state/sync_retry.dart';

import '../support/music_data_fakes.dart';
import '../support/retry_fakes.dart';

class _Network extends SteadyNetwork {
  bool none = false;
  @override
  Future<bool> isDefinitelyOffline() async => none;
}

void main() {
  late HandRetryScheduler timer;
  late _Network network;
  late ProviderContainer container;
  late SyncRetry retry;
  var asked = 0;

  setUp(() {
    asked = 0;
    timer = HandRetryScheduler();
    network = _Network();
    container = ProviderContainer(
      overrides: [
        retrySchedulerFactoryProvider.overrideWithValue(() => timer),
        connectivityServiceProvider.overrideWithValue(network),
      ],
    );
    addTearDown(container.dispose);
    retry = container.read(
      Provider((ref) => SyncRetry(ref, () async => asked++)),
    );
  });

  test('asks once for several failures, and stops once all is sent', () async {
    retry
      ..failed()
      ..failed();
    expect(timer.delays, hasLength(1));
    await timer.elapse();
    expect(asked, 1);
    retry
      ..failed()
      ..reset();
    await timer.elapse();
    expect(asked, 1);
  });

  test('leaves it to the return of the network when there is none', () async {
    network.none = true;
    retry.failed();
    await timer.elapse();
    expect(asked, 0);
    expect(timer.pending, isNull);
    network.none = false;
    retry
      ..reset()
      ..failed();
    await timer.elapse();
    expect(asked, 1);
  });

  test('a network that comes and goes does not pile up the tries', () async {
    final answers = <Completer<void>>[];
    var underWay = 0, most = 0;
    final shaky = container.read(
      Provider(
        (ref) => SyncRetry(ref, () async {
          underWay++;
          if (underWay > most) most = underWay;
          final answer = Completer<void>();
          answers.add(answer);
          await answer.future;
          underWay--;
        }),
      ),
    );
    Future<void> answer(int question) async {
      answers[question].complete();
      await pumpEventQueue();
    }

    for (var i = 0; i < 10; i++) {
      unawaited(shaky.networkIsBack());
      shaky.failed();
    }
    await pumpEventQueue();
    expect(answers, hasLength(1), reason: 'one under way');
    await answer(0);
    expect(answers, hasLength(2), reason: 'one more for the nine others');
    await timer.elapse();
    await answer(1);
    expect(answers, hasLength(3), reason: 'the only try that waited');
    await answer(2);
    expect(answers, hasLength(3));
    expect(timer.pending, isNull);
    expect(most, 1);
  });

  test('ends with its provider', () async {
    retry.failed();
    container.dispose();
    retry.failed();
    await timer.elapse();
    expect(asked, 0);
  });

  test('waits with a real timer in the app', () {
    final plain = ProviderContainer();
    addTearDown(plain.dispose);
    expect(
      plain.read(retrySchedulerFactoryProvider)(),
      isA<TimerRetryScheduler>(),
    );
  });
}
