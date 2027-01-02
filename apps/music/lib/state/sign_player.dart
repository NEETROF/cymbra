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
import 'measure_sounds.dart';
import 'note_ornament.dart';
import 'player_notifier.dart';
import 'score_font.dart';

part 'sign_player.g.dart';

/// Where the example of a sign is: its sound can take a moment to load, or be
/// missing.
enum SignPlayback { rest, loading, playing, unavailable }

/// Plays the example of a sign from the sign list. Leaving the list stops it.
@riverpod
class SignPlayer extends _$SignPlayer {
  late AudioService _audio;
  final _timers = <Timer>{};
  final _held = <({int pitch, bool drum})>{};

  /// Set once the drum sounds were loaded for the examples, not for a piece: the
  /// piano comes back for a piano sign, and when the list is left.
  ScoreFont? _borrowed;

  /// Set while the piano is being given back.
  Future<void>? _pianoBack;
  int _run = 0;

  @override
  SignPlayback build() {
    _audio = ref.watch(audioServiceProvider);
    ref.onDispose(() {
      _silence();
      unawaited(_borrowed?.setScoreFamily(percussion: false));
    });
    return SignPlayback.rest;
  }

  /// Plays [sign] from its start, on the piano or on the drums. Asked again
  /// while the sound loads, the last sign asked is the one heard.
  Future<void> play(MusicSign sign, {required bool percussion}) =>
      _play(signSounds(sign, percussion: percussion), percussion: percussion);

  /// Plays [ornament] alone, on the piano: whether an instrument is there or not.
  Future<void> playOrnament(NoteOrnament ornament) =>
      _play(ornamentSounds(ornament), percussion: false);

  /// Plays the played bar [measure] of the open piece, which pauses.
  Future<void> playMeasure(int measure) {
    ref.read(playerProvider.notifier).setPlaying(false);
    final piece = ref.read(playerProvider);
    return _play(measureSounds(piece, measure), percussion: piece.isPercussion);
  }

  Future<void> _play(List<SignSound> sounds, {required bool percussion}) async {
    _silence();
    final run = _run;
    if (percussion ? !_kitInPlace : _borrowed != null || _pianoBack != null) {
      state = SignPlayback.loading;
      final ready = percussion ? await _borrowKit() : await _giveBack();
      if (run != _run) return;
      if (!ready) {
        state = SignPlayback.unavailable;
        return;
      }
    }
    state = SignPlayback.playing;
    var end = 0;
    for (final sound in sounds) {
      _after(sound.atMs, () => _start(sound, drum: percussion));
      final pitch = sound.pitch;
      if (pitch == null) continue;
      final release = sound.atMs + sound.ms;
      _after(release, () => _release((pitch: pitch, drum: percussion)));
      if (release > end) end = release;
    }
    _after(end, () => state = SignPlayback.rest);
  }

  bool get _kitInPlace => ref.read(scoreFontProvider) == KitFontStatus.ready;

  Future<bool> _borrowKit() {
    final font = ref.read(scoreFontProvider.notifier);
    if (ref.read(scoreFontProvider) == KitFontStatus.inactive) _borrowed = font;
    return font.ensureKit();
  }

  /// Gives the borrowed kit back, and waits for the piano to be in place.
  Future<bool> _giveBack() async {
    if (_borrowed case final font?) {
      _borrowed = null;
      _pianoBack = font.setScoreFamily(percussion: false);
    }
    final back = _pianoBack;
    await back;
    if (_pianoBack == back) _pianoBack = null;
    return true;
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
