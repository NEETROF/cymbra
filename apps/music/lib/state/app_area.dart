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

import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/course_catalog_service.dart';
import 'instrument_context.dart';
import 'session_notifier.dart';
import 'session_state.dart';

part 'app_area.g.dart';

/// The main areas of the app (change: restyle-music-app, `music-app-navigation`).
/// [profile] has its own place in the rail, apart from the others.
enum AppArea {
  play,
  path,
  catalogue,
  community,
  sounds,
  profile;

  /// Whether the existing screen of this area only works with an account. A
  /// guest sees the entry and is offered to sign in. [catalogue] and
  /// [community] have a guest version.
  bool get needsAccount => switch (this) {
    play || path || catalogue || community => false,
    sounds || profile => true,
  };
}

/// The instruments that have at least one lesson, from the last list received:
/// the server's when it has answered, the stored one until then and offline. So
/// losing the network never changes the answer.
@riverpod
Set<AppInstrument> instrumentsWithLessons(Ref ref) {
  final stored = ref.watch(storedCoursesProvider).valueOrNull;
  final received = ref.watch(canUseOnlineServicesProvider)
      ? ref.watch(coursesProvider).valueOrNull
      : null;
  return {
    for (final lesson in received ?? stored ?? const [])
      ?switch (lesson.instrument) {
        'piano' || 'keyboard' => AppInstrument.keyboard,
        'drums' || 'percussion' => AppInstrument.drums,
        _ => null,
      },
  };
}

/// Whether Path is in the rail: only for an instrument that has lessons.
@riverpod
bool pathVisible(Ref ref) => ref
    .watch(instrumentsWithLessonsProvider)
    .contains(ref.watch(effectiveInstrumentContextProvider));

/// The area a guest was reaching when asked to sign in. Outlives the rail, which
/// goes away while the session is replaced and while a new account picks its
/// name; [CurrentArea] then starts there, once.
@Riverpod(keepAlive: true)
class WantedArea extends _$WantedArea {
  @override
  AppArea? build() {
    // Giving up on the way (or signing out) leaves nothing to go on to.
    ref.listen(sessionNotifierProvider, (_, session) {
      if (session is SessionUnauthenticated || session is SessionGuest) {
        forget();
      }
    });
    return null;
  }

  void want(AppArea area) => state = area;

  void forget() => state = null;
}

/// Where the player goes once out of a piece, chosen at the end of it.
enum AfterPiece { home, catalogue, scores }

/// Set by the end of a piece, which covers the areas; the rail goes there and
/// clears it.
@Riverpod(keepAlive: true)
class NextAfterPiece extends _$NextAfterPiece {
  @override
  AfterPiece? build() => null;

  void go(AfterPiece where) => state = where;

  void clear() => state = null;
}

/// The area on screen. Lives as long as the rail does: the app opens on Play
/// (or on the [WantedArea] of a guest who just signed in), and so does the next
/// session after a sign-out.
@riverpod
class CurrentArea extends _$CurrentArea {
  @override
  AppArea build() {
    ref.listen(pathVisibleProvider, (_, visible) {
      if (!visible && state == AppArea.path) state = AppArea.play;
    });
    final wanted = ref.read(wantedAreaProvider);
    return wanted != null && ref.read(canUseOnlineServicesProvider)
        ? wanted
        : AppArea.play;
  }

  void select(AppArea area) => state = area;
}
