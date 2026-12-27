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

import '../services/midi_service.dart';
import '../src/rust/api/midi.dart' show MidiEvent, MidiEventKind;
import 'drum_input_mapping_notifier.dart';
import 'drum_kit.dart';

part 'struck_piece.g.dart';

/// How long a piece stays lit after a stroke, long enough to look up from the
/// pad and see it.
const Duration kStruckPieceLit = Duration(milliseconds: 900);

/// The piece of the kit just struck, as the app understands it once the device
/// is set up; null when nothing was struck lately.
///
/// It only observes the input: the player goes on sounding what arrives.
@riverpod
class StruckPiece extends _$StruckPiece {
  Timer? _fade;

  @override
  String? build() {
    final strokes = ref
        .watch(midiServiceProvider)
        .events()
        .listen(_onEvent, onError: (Object _) {});
    ref.onDispose(() {
      strokes.cancel();
      _fade?.cancel();
    });
    return null;
  }

  void _onEvent(MidiEvent event) {
    if (event.kind != MidiEventKind.noteOn) return;
    state = drumPieceIdOf(
      ref.read(activeDrumMappingProvider).translate(event.pitch),
    );
    _fade?.cancel();
    _fade = Timer(kStruckPieceLit, () => state = null);
  }
}
