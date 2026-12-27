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

import '../notation/music_signs.dart';
import '../notation/sign_sounds.dart';
import '../services/audio_service.dart';
import 'score_font.dart';

part 'sign_player.g.dart';

/// Plays the example of a sign from the sign list. The state is the sign being
/// heard, or null. Leaving the list stops it.
@riverpod
class SignPlayer extends _$SignPlayer {
  late AudioService _audio;
  final _timers = <Timer>{};
  final _held = <({int pitch, bool drum})>{};

  /// Set once the drum sounds were loaded for the examples, not for a piece: the
  /// piano comes back when the list is left.
  ScoreFont? _borrowed;
  int _run = 0;

  @override
  MusicSign? build() {
    _audio = ref.watch(audioServiceProvider);
    ref.onDispose(() {
      _silence();
      unawaited(_borrowed?.setScoreFamily(percussion: false));
    });
    return null;
  }

  /// Plays [sign] from its start, on the piano or on the drums.
  Future<void> play(MusicSign sign, {required bool percussion}) async {
    _silence();
    final run = _run;
    state = sign;
    if (percussion && !await _kitReady()) {
      if (run == _run) state = null;
      return;
    }
    if (run != _run) return;
    var end = 0;
    for (final sound in signSounds(sign, percussion: percussion)) {
      _after(sound.atMs, () => _start(sound, drum: percussion));
      final pitch = sound.pitch;
      if (pitch == null) continue;
      final release = sound.atMs + sound.ms;
      _after(release, () => _release((pitch: pitch, drum: percussion)));
      if (release > end) end = release;
    }
    _after(end, () => state = null);
  }

  Future<bool> _kitReady() async {
    KitFontStatus status() => ref.read(scoreFontProvider);
    if (status() == KitFontStatus.inactive) {
      final font = ref.read(scoreFontProvider.notifier);
      _borrowed = font;
      await font.setScoreFamily(percussion: true);
    }
    return status() == KitFontStatus.ready;
  }

  void _start(SignSound sound, {required bool drum}) {
    final pitch = sound.pitch;
    if (pitch == null) {
      _audio.metronomeClick(accent: sound.accent);
      return;
    }
    _held.add((pitch: pitch, drum: drum));
    if (drum) {
      _audio.drumOn(pitch, velocity: sound.velocity);
    } else {
      _audio.noteOn(pitch, velocity: sound.velocity);
    }
  }

  void _release(({int pitch, bool drum}) voice) {
    if (!_held.remove(voice)) return;
    voice.drum ? _audio.drumOff(voice.pitch) : _audio.noteOff(voice.pitch);
  }

  void _after(int ms, void Function() action) {
    late final Timer timer;
    timer = Timer(Duration(milliseconds: ms), () {
      _timers.remove(timer);
      action();
    });
    _timers.add(timer);
  }

  void _silence() {
    _run++;
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    _held.toList().forEach(_release);
  }
}
