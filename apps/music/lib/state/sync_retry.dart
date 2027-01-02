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
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import 'play_sync_notifier.dart';

part 'sync_retry.g.dart';

/// Makes the timer of one [SyncRetry]. Override in tests to fire it by hand.
@Riverpod(keepAlive: true)
PlayRetryScheduler Function() retrySchedulerFactory(Ref ref) =>
    TimerRetryScheduler.new;

/// Asks again for what the server did not get, as the finished plays do, with the same
/// growing delays. The network is announced a little before it answers: one try at its
/// return is not enough. However often the network comes and goes, one question is
/// under way at most, and one try waits at most.
class SyncRetry {
  /// Ends with the provider of [ref].
  SyncRetry(Ref ref, this._again)
    : _scheduler = ref.read(retrySchedulerFactoryProvider)(),
      _connectivity = ref.read(connectivityServiceProvider) {
    ref.onDispose(() {
      _ended = true;
      _scheduler.cancel();
    });
  }

  final Future<void> Function() _again;
  final PlayRetryScheduler _scheduler;
  final ConnectivityService _connectivity;
  int _attempt = 0;
  int _turn = 0;
  bool _waiting = false;
  Future<void>? _running;
  bool _askAgain = false;
  bool _ended = false;

  /// The network is back: asks at once, with the delays from the start.
  Future<void> networkIsBack() {
    reset();
    return ask();
  }

  /// Asks now. Asked for while a question is under way, one more follows it, however
  /// many times.
  Future<void> ask() {
    if (_running case final running?) {
      _askAgain = true;
      return running;
    }
    return during(_again());
  }

  /// [question] is under way: what is asked for meanwhile follows it.
  Future<void> during(Future<void> question) => _running = () async {
    try {
      await question;
      while (_askAgain && !_ended) {
        _askAgain = false;
        await _again();
      }
    } finally {
      _running = null;
    }
  }();

  /// Something was not sent, or not read. Without any network nothing is asked: its
  /// return does it.
  void failed() {
    if (_ended || _waiting) return;
    _waiting = true;
    _attempt++;
    final turn = ++_turn;
    _scheduler.schedule(playOutboxBackoff(_attempt), () async {
      final offline = await _connectivity.isDefinitelyOffline();
      // Another try was put in its place meanwhile.
      if (_ended || !_waiting || turn != _turn) return;
      _waiting = false;
      if (!offline) await ask();
    });
  }

  /// The server has everything, or the network is back: the delays start again.
  void reset() {
    _attempt = 0;
    _waiting = false;
    _scheduler.cancel();
  }
}
