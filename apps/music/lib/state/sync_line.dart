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

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import 'course_completion_notifier.dart';
import 'places_unsent.dart';
import 'play_sync_notifier.dart';
import 'recent_pieces.dart';
import 'session_notifier.dart';
import 'today_ledger.dart';

part 'sync_line.g.dart';

/// How many things done here the server does not have: plays, lessons, activities of
/// the day. The pieces in progress count for one. A guest has nothing to send.
@riverpod
int unsentCount(Ref ref) {
  if (ref.watch(currentUserIdProvider) == null) return 0;
  final int plays = ref.watch(playSyncNotifierProvider);
  final int lessons = ref.watch(
    courseCompletionProvider.select((s) => s.unsent.length),
  );
  final int day = ref.watch(todayLedgerProvider.select((s) => s.unsentCount));
  final pieces = ref.watch(placesUnsentProvider) ? 1 : 0;
  return plays + lessons + day + pieces;
}

/// Sends what [unsentCount] counts; ends once the server answered, or did not. What
/// stays unsent says it: one that fails does not stop the others.
Future<void> sendEverything(Ref ref) async {
  await Future.wait([
    _quietly(ref.read(playSyncNotifierProvider.notifier).drain),
    _quietly(ref.read(courseCompletionProvider.notifier).syncNow),
    _quietly(ref.read(todayLedgerProvider.notifier).syncNow),
    _quietly(ref.read(recentPiecesProvider.notifier).syncNow),
  ]);
}

Future<void> _quietly(Future<void> Function() send) async {
  try {
    await send();
  } catch (e) {
    debugPrint('not synchronised ($e)');
  }
}

enum SyncPhase { hidden, waiting, sending, done, offline, failed }

typedef SyncLineState = ({SyncPhase phase, int count});

/// The line of the profile that says what is still to send, and sends it at once
/// when asked (change: add-music-sync-line). What is sent by itself goes on without it.
@riverpod
class SyncLine extends _$SyncLine {
  /// A play is sent in less than that: the line must not flash after each.
  static const patience = Duration(seconds: 3);
  static const shortestSending = Duration(milliseconds: 600);
  static const doneShown = Duration(seconds: 2);

  Timer? _timer;
  bool _ended = false;

  int get _count => ref.read(unsentCountProvider);
  bool get _offline => ref.read(isOnlineNowProvider).valueOrNull == false;

  SyncLineState get _waiting =>
      (phase: _offline ? SyncPhase.offline : SyncPhase.waiting, count: _count);

  @override
  SyncLineState build() {
    ref.onDispose(() {
      _ended = true;
      _timer?.cancel();
    });
    ref.listen(unsentCountProvider, (_, count) => _counted(count));
    ref.listen(isOnlineNowProvider, (_, _) {
      switch (state.phase) {
        case SyncPhase.waiting || SyncPhase.offline || SyncPhase.failed:
          state = _waiting;
        case SyncPhase.hidden || SyncPhase.sending || SyncPhase.done:
      }
    });
    // Already there when the page opens: it did not just happen.
    return _count > 0 ? _waiting : (phase: SyncPhase.hidden, count: 0);
  }

  void _counted(int count) {
    switch (state.phase) {
      case SyncPhase.sending:
        break;
      case SyncPhase.hidden || SyncPhase.done:
        // Once the line says it is done, it looks again by itself.
        if (state.phase == SyncPhase.done) break;
        if (count == 0) {
          _timer?.cancel();
        } else if (!(_timer?.isActive ?? false)) {
          _later(patience, _showWaiting);
        }
      case SyncPhase.waiting || SyncPhase.offline || SyncPhase.failed:
        count == 0 ? _done() : state = (phase: state.phase, count: count);
    }
  }

  void _later(Duration delay, void Function() then) {
    _timer?.cancel();
    _timer = Timer(delay, then);
  }

  void _showWaiting() {
    state = _count > 0 ? _waiting : (phase: SyncPhase.hidden, count: 0);
  }

  void _done() {
    state = (phase: SyncPhase.done, count: 0);
    _later(doneShown, _showWaiting);
  }

  /// Sends everything now. Does nothing while it is being sent, nor without network:
  /// tries never pile up.
  Future<void> sendNow() async {
    if (state.phase != SyncPhase.waiting && state.phase != SyncPhase.failed) {
      return;
    }
    _timer?.cancel();
    state = (phase: SyncPhase.sending, count: _count);
    await Future.wait([
      Future<void>.delayed(shortestSending),
      sendEverything(ref),
    ]);
    if (_ended) return;
    if (_count == 0) return _done();
    state = _offline ? _waiting : (phase: SyncPhase.failed, count: _count);
  }
}
