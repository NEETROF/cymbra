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
import 'package:music/state/session_notifier.dart';
import 'package:music/state/session_state.dart';

/// A session that is what it is told from the start. By default, a guest.
class FixedSession extends SessionNotifier {
  FixedSession([this._session = const SessionState.guest()]);
  final SessionState _session;

  @override
  SessionState build() => _session;
}
