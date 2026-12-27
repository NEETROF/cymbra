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

import 'package:flutter/scheduler.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/audio_service.dart';
import '../services/soundfont_preview_service.dart';
import '../services/soundfont_source.dart';
import 'piano_catalog.dart';
import 'player_data.dart' show scoreNoteEdges;
import 'selected_kit.dart';
import 'selected_piano.dart';
import 'sound_preview_sample.dart';
import 'sound_shelf.dart';

part 'sound_audition.freezed.dart';
part 'sound_audition.g.dart';

/// What the player must be told about a sound that did not play.
enum SoundAuditionCue { failed, noExample }

@freezed
abstract class SoundAuditionState with _$SoundAuditionState {
  const factory SoundAuditionState({
    /// The sound whose example plays, or null.
    String? playingId,

    /// Keys or drums that sound now, by MIDI number.
    @Default(<int>{}) Set<int> sounding,

    /// Locked sounds found to have no example on the server.
    @Default(<String>{}) Set<String> withoutExample,
    SoundAuditionCue? cue,

    /// Goes up with every [cue], so the same one twice is told twice.
    @Default(0) int cueSeq,
  }) = _SoundAuditionState;
}

/// Lets sounds be heard on the Sounds screen: an example of any of them, and
/// the one in use under the player's fingers (change: restyle-music-app).
///
/// A locked sound is heard through a clip made by the server: its file is never
/// downloaded. The others play a short piece on the synthesizer.
///
/// Listening replaces the sound the whole app plays with, so the chosen one is
/// put back when an example stops, and the piano when the screen closes.
@riverpod
class SoundAudition extends _$SoundAudition {
  late AudioService _audio;
  late SoundFontPreviewService _clips;
  late Ticker _ticker;

  /// The sound in the synthesizer, or null when another part of the app set it.
  String? _loadedId;
  Future<bool>? _loading;

  /// Whether the synthesizer may hold something else than the chosen piano,
  /// which the app puts there itself.
  bool _replaced = false;
  String? _pianoPath;

  /// Goes up at every start and stop: what was awaited before is then dropped.
  int _run = 0;

  /// Whether a clip was asked for: it plays, or is on its way.
  bool _clip = false;
  bool _closed = false;

  /// Goes up at every sound chosen: only the last one is told about.
  int _choice = 0;

  /// Keys the player holds down.
  final _held = <int>{};

  // The example being played.
  bool _seeded = false;
  Duration _lastTick = Duration.zero;
  double _elapsedMs = 0;
  final _playing = <int>{};

  @override
  SoundAuditionState build() {
    _audio = ref.read(audioServiceProvider);
    _clips = ref.read(soundFontPreviewServiceProvider);
    _ticker = Ticker(_onTick);
    ref
      ..onDispose(_close)
      ..listen(selectedPianoProvider, (_, _) {
        // Choosing a piano loads it from there.
        _replaced = false;
        _selectionChanged();
      })
      ..listen(selectedKitProvider, (_, _) => _selectionChanged())
      ..listen(
        shelfFamilyProvider,
        (_, _) => _selectionChanged(otherInstrument: true),
      );
    unawaited(_open());
    return const SoundAuditionState();
  }

  Future<void> _open() async {
    // Leaves `build` before anything reads the state.
    await null;
    if (_closed) return;
    unawaited(_audio.init());
    // Parsed ahead, so the first example starts at once.
    _sample;
    unawaited(_rememberPiano());
    // The app keeps a piano loaded; a kit is brought in for this screen.
    if (_percussion) unawaited(_ensure(_current));
  }

  void _close() {
    _closed = true;
    _run++;
    _ticker.dispose();
    _audio.allNotesOff();
    unawaited(_clips.stop());
    if (_pianoPath case final path?) unawaited(_audio.loadSoundFont(path));
  }

  bool get _percussion =>
      ref.read(shelfFamilyProvider) == SoundFamily.percussion;

  PianoEntry get _current => ref.read(soundShelfProvider).current.entry;

  CardPreviewScore? get _sample =>
      (_percussion
              ? ref.read(kitPreviewSampleProvider)
              : ref.read(soundPreviewSampleProvider))
          .valueOrNull;

  Future<void> _rememberPiano() async {
    final id = ref.read(selectedPianoProvider);
    final entry = ref
        .read(pianoCatalogProvider)
        .firstWhere((e) => e.id == id, orElse: () => defaultPiano);
    try {
      final path = await ref.read(soundFontSourceProvider).resolve(entry);
      _pianoPath = path;
    } catch (_) {
      // Without it, the last sound loaded stays.
    }
  }

  void _selectionChanged({bool otherInstrument = false}) {
    if (_closed) return;
    _loadedId = null;
    unawaited(_rememberPiano());
    stop();
    if (_percussion || otherInstrument) unawaited(_ensure(_current));
  }

  /// Puts [entry] in the synthesizer, unless it is there. False when it cannot
  /// be heard.
  Future<bool> _ensure(PianoEntry entry) {
    if (_loadedId == entry.id) return _loading ?? Future.value(true);
    _loadedId = entry.id;
    return _loading = _load(entry);
  }

  Future<bool> _load(PianoEntry entry) async {
    var loaded = false;
    try {
      final path = await ref.read(soundFontSourceProvider).resolve(entry);
      if (_closed || _loadedId != entry.id) return false;
      _replaced = true;
      loaded = await _audio.loadSoundFontAwaited(path);
    } catch (_) {
      // Told to the player by whoever asked for the sound.
    }
    if (!loaded && _loadedId == entry.id) _loadedId = null;
    return loaded;
  }

  /// Makes [sound] the one the player plays with, and tells when it cannot be.
  Future<void> choose(ShelfSound sound) async {
    final choice = ++_choice;
    switch (sound.entry.family) {
      case SoundFamily.keyboard:
        await ref.read(selectedPianoProvider.notifier).select(sound.id);
        if (_closed || choice != _choice) return;
        // The default piano takes the place of one that cannot be loaded.
        if (ref.read(selectedPianoProvider) == sound.id) return;
      case SoundFamily.percussion:
        final selected = ref
            .read(selectedKitProvider.notifier)
            .select(sound.id);
        // Its selection brings the kit in: this is the same loading.
        final heard = await _ensure(sound.entry);
        await selected;
        if (_closed || choice != _choice) return;
        // Not told when another sound took its place meanwhile.
        if (heard || _loadedId != null) return;
    }
    _tell(SoundAuditionCue.failed);
  }

  /// Plays the example of [sound], or stops it when it is the one playing.
  Future<void> toggle(ShelfSound sound) async {
    final playing = state.playingId == sound.id;
    stop();
    if (playing) return;
    final run = ++_run;
    await (sound.locked ? _playClip(sound, run) : _playSample(sound, run));
  }

  Future<void> _playSample(ShelfSound sound, int run) async {
    final heard = await _ensure(sound.entry);
    if (run != _run) return;
    if (!heard) {
      // The player touched the instrument meanwhile: its sound came instead.
      if (_loadedId != null) return;
      _tell(SoundAuditionCue.failed);
      // The synthesizer still holds the example heard before.
      if (_replaced && sound.id != _current.id) unawaited(_ensure(_current));
      return;
    }
    _clip = false;
    _seeded = false;
    _lastTick = Duration.zero;
    state = state.copyWith(playingId: sound.id);
    unawaited(_ticker.start());
  }

  Future<void> _playClip(ShelfSound sound, int run) async {
    final bool played;
    _clip = true;
    try {
      played = await _clips.audition(sound.id);
    } catch (_) {
      if (run != _run) return;
      _clip = false;
      return _tell(SoundAuditionCue.failed);
    }
    if (run != _run) return;
    if (!played) {
      _clip = false;
      state = state.copyWith(
        withoutExample: {...state.withoutExample, sound.id},
      );
      return _tell(SoundAuditionCue.noExample);
    }
    state = state.copyWith(playingId: sound.id);
  }

  void _tell(SoundAuditionCue cue) =>
      state = state.copyWith(cue: cue, cueSeq: state.cueSeq + 1);

  /// Stops the example, and puts the chosen sound back.
  void stop() {
    _run++;
    if (_clip) {
      unawaited(_clips.stop());
      _clip = false;
    } else if (state.playingId != null) {
      _ticker.stop();
      _audio.allNotesOff();
      _playing.clear();
      if (_loadedId != null) unawaited(_ensure(_current));
    }
    if (state.playingId == null) return;
    state = state.copyWith(playingId: null, sounding: {..._held});
  }

  /// The player puts a finger on [key], a MIDI number.
  Future<void> press(int key) async {
    if (!_held.add(key)) return;
    // The example of another sound gives way to the player.
    final playing = state.playingId;
    if (_clip || (playing != null && playing != _current.id)) stop();
    _showSounding();
    if ((_percussion || _replaced) && !await _ensure(_current)) return;
    if (_closed) return;
    // A stroke rings by itself; a key let go meanwhile stays silent.
    if (_percussion) {
      _audio.drumOn(key);
    } else if (_held.contains(key)) {
      _audio.noteOn(key);
    }
  }

  void release(int key) {
    if (!_held.remove(key)) return;
    _percussion ? _audio.drumOff(key) : _audio.noteOff(key);
    _showSounding();
  }

  void _showSounding() =>
      state = state.copyWith(sounding: {..._held, ..._playing});

  void _onTick(Duration elapsed) {
    final sample = _sample;
    if (sample == null || sample.isEmpty) {
      _lastTick = elapsed;
      return;
    }
    if (!_seeded) {
      _elapsedMs = sample.startMs;
      _seeded = true;
      _lastTick = elapsed;
      return;
    }
    final step = (elapsed - _lastTick).inMicroseconds / 1000.0;
    _lastTick = elapsed;
    if (step <= 0 || step > 100) return; // a frame that came too late

    final next = _elapsedMs + step;
    if (sample.songEndMs > 0 && next >= sample.songEndMs) {
      // Plays again until the player stops it.
      _audio.allNotesOff();
      _playing.clear();
      _elapsedMs = sample.startMs;
      return _showSounding();
    }
    final edges = scoreNoteEdges(
      visible: sample.notes,
      from: _elapsedMs,
      to: next,
      sounding: _playing,
    );
    _elapsedMs = next;
    if (edges.starts.isEmpty && edges.stops.isEmpty) return;
    for (final key in edges.stops) {
      sample.isPercussion ? _audio.drumOff(key) : _audio.noteOff(key);
      _playing.remove(key);
    }
    for (final key in edges.starts) {
      sample.isPercussion ? _audio.drumOn(key) : _audio.noteOn(key);
      _playing.add(key);
    }
    _showSounding();
  }
}
