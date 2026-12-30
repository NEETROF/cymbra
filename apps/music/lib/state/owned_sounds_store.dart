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

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/preferences_service.dart';

part 'owned_sounds_store.g.dart';

/// Which costed sounds the server once gave to each account, kept on this
/// device. A sound downloaded while an account had it stays usable by that
/// account when its plan ends, and by no other account.
class OwnedSoundsStore {
  const OwnedSoundsStore(this._prefs);

  final PreferencesService _prefs;

  /// The account whose sounds were read last: who is signed in when the app
  /// starts offline, before the account is known.
  static const String lastKey = 'sounds_owned_by';

  static String keyOf(String userId) => 'sounds_owned:$userId';

  /// Those of [userId], or of the last account when it is null.
  Future<Set<String>> read(String? userId) async {
    try {
      final account = userId ?? await _prefs.getString(lastKey);
      if (account == null) return const {};
      final stored = await _prefs.getString(keyOf(account));
      return stored == null
          ? const {}
          : {...(jsonDecode(stored) as List).cast<String>()};
    } catch (e) {
      debugPrint('owned sounds not read: $e');
      return const {};
    }
  }

  /// Adds [ids] to those of [userId]. Nothing is ever taken away here.
  Future<void> add(String userId, Set<String> ids) async {
    try {
      await _prefs.setString(lastKey, userId);
      final known = await read(userId);
      if (known.containsAll(ids)) return;
      await _prefs.setString(keyOf(userId), jsonEncode([...known, ...ids]));
    } catch (e) {
      debugPrint('owned sounds not kept: $e');
    }
  }
}

@Riverpod(keepAlive: true)
OwnedSoundsStore ownedSoundsStore(Ref ref) =>
    OwnedSoundsStore(ref.watch(preferencesServiceProvider));
