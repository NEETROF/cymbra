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

/// Stands in for the app's file: one piano, loaded once by the audio service.
/// A drum score is listed and not played, so no kit is ever installed.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

enum KitFontStatus { inactive, loading, ready, unavailable }

final scoreFontProvider = NotifierProvider<ScoreFont, KitFontStatus>(
  ScoreFont.new,
);

class ScoreFont extends Notifier<KitFontStatus> {
  @override
  KitFontStatus build() => KitFontStatus.inactive;

  Future<void> setScoreFamily({required bool percussion}) async {}
}
