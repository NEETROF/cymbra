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
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/catalog_service.dart';
import 'catalog_search_notifier.dart';
import 'search_text.dart';

part 'composer_suggestions.freezed.dart';
part 'composer_suggestions.g.dart';

@freezed
abstract class ComposerSuggestionsState with _$ComposerSuggestionsState {
  const ComposerSuggestionsState._();

  const factory ComposerSuggestionsState({
    @Default('') String text,

    /// The names found for [text]; `null` while there is no answer, which is
    /// also what a lost network gives.
    List<ComposerSuggestion>? names,
  }) = _ComposerSuggestionsState;

  bool get noMatch => names?.isEmpty ?? false;
}

/// The composers proposed while the player types (change:
/// extend-music-catalogue-filters).
@riverpod
class ComposerSuggestions extends _$ComposerSuggestions {
  static const int _minLetters = 2;
  static const Duration _pause = Duration(milliseconds: 300);

  Timer? _timer;
  bool _gone = false;

  @override
  ComposerSuggestionsState build() {
    ref.onDispose(() {
      _gone = true;
      _timer?.cancel();
    });
    return const ComposerSuggestionsState();
  }

  void type(String text) {
    _timer?.cancel();
    final enough = foldWords(text).join().length >= _minLetters;
    // The names already there stay until the next answer, so the list does not
    // blink at each letter.
    state = state.copyWith(text: text, names: enough ? state.names : null);
    if (enough) _timer = Timer(_pause, () => unawaited(_ask(text)));
  }

  Future<void> _ask(String text) async {
    List<ComposerSuggestion>? names;
    try {
      names = await ref
          .read(catalogServiceProvider)
          .suggestComposers(
            text.trim(),
            instrument: ref.read(catalogInstrumentProvider),
          );
    } catch (e) {
      // The field goes on working as plain text.
      debugPrint('composers: no suggestion: $e');
    }
    // An answer to an older text is of no use.
    if (!_gone && state.text == text) {
      state = state.copyWith(names: names);
    }
  }
}
