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

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import 'session_notifier.dart';
import 'sync_line.dart';

part 'sign_out.g.dart';

enum SignOutStep { idle, sending, offline, failed, leaving }

/// Signing out, [count] being what the server does not have.
typedef SignOutState = ({SignOutStep step, int count});

extension SignOutAsks on SignOutState {
  /// Whether the player has something to read, or to choose, before they leave.
  bool get asks => switch (step) {
    SignOutStep.sending || SignOutStep.offline || SignOutStep.failed => true,
    SignOutStep.idle || SignOutStep.leaving => false,
  };
}

/// Signs out once what is left is sent, or once the player wants to leave all the
/// same: it then stays on the device, for this account only (change:
/// add-music-sign-out).
@Riverpod(keepAlive: true)
class SignOut extends _$SignOut {
  /// Nobody waits longer than that to leave.
  static const patience = Duration(seconds: 5);
  static const shortestSending = Duration(milliseconds: 600);

  /// Changes when what is under way is no longer wanted.
  int _try = 0;

  int get _count => ref.read(unsentCountProvider);

  @override
  SignOutState build() => (step: SignOutStep.idle, count: 0);

  Future<void> ask() async {
    if (state.step == SignOutStep.sending ||
        state.step == SignOutStep.leaving) {
      return;
    }
    final mine = ++_try;
    final count = _count;
    if (count == 0) return leave();
    final online = await _online();
    if (mine != _try) return;
    if (!online) {
      state = (step: SignOutStep.offline, count: count);
      return;
    }
    state = (step: SignOutStep.sending, count: count);
    final counting = ref.listen(unsentCountProvider, (_, left) {
      // The last one is not "0 left": the window closes.
      if (mine == _try && left > 0) {
        state = (step: SignOutStep.sending, count: left);
      }
    });
    await Future.wait([
      Future<void>.delayed(shortestSending),
      sendEverything(ref).timeout(patience, onTimeout: () {}),
    ]);
    counting.close();
    if (mine != _try) return;
    if (_count == 0) return leave();
    final stillOnline = await _online();
    if (mine != _try) return;
    state = (
      step: stillOnline ? SignOutStep.failed : SignOutStep.offline,
      count: _count,
    );
  }

  /// Stays signed in. What is being sent goes on.
  void cancel() {
    if (!state.asks) return;
    _try++;
    state = (step: SignOutStep.idle, count: 0);
  }

  Future<void> leave() async {
    if (state.step == SignOutStep.leaving) return;
    _try++;
    state = (step: SignOutStep.leaving, count: 0);
    try {
      await ref.read(sessionNotifierProvider.notifier).signOut();
    } finally {
      state = (step: SignOutStep.idle, count: 0);
    }
  }

  /// A device that cannot say is asked to send: the server will tell.
  Future<bool> _online() async {
    try {
      return await ref.read(connectivityServiceProvider).isOnline();
    } catch (_) {
      return true;
    }
  }
}
