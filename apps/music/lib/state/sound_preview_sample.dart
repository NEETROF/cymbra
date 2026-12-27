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

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/notation_engine.dart';
import '../src/rust/api/musicxml.dart' show TimeSignature;
import 'notation_playback.dart';
import 'player_data.dart';

part 'sound_preview_sample.g.dart';

/// The parsed, playback-ready form of a short score auditioned outside the
/// player: the timed notes and rests, and the timing attributes that go with
/// them, derived through the same notation pipeline as the player.
class CardPreviewScore {
  const CardPreviewScore({
    required this.notes,
    required this.rests,
    this.tieContinuations = const [],
    required this.songEndMs,
    required this.bpm,
    required this.keyFifths,
    this.measureKeyFifths = const [],
    this.measureTimes = const [],
    required this.beats,
    required this.beatType,
    required this.measureStartMs,
    required this.startMs,
    this.isPercussion = false,
  });

  final List<TimedNote> notes;
  final List<TimedRest> rests;

  /// Render-only tie continuations (see [DerivedPlayback.tieContinuations]).
  final List<TimedNote> tieContinuations;
  final double songEndMs;
  final int bpm;
  final int keyFifths;
  final List<int> measureKeyFifths;
  final List<TimeSignature> measureTimes;
  final int beats;
  final int beatType;
  final List<int> measureStartMs;

  /// Playhead start (leading silence trimmed) — the preview loops back here.
  final double startMs;

  /// Whether the previewed score is percussion (change:
  /// add-drum-audio-channel): the card sounds it on the drum channel with a
  /// kit font, never as piano pitches.
  final bool isPercussion;

  bool get isEmpty => notes.isEmpty;
}

/// A short **bundled** score used to audition an instrument sound in the sound hub
/// (change: add-soundfont-moderation) — parsed through the SAME notation pipeline
/// the player uses, so tapping a sound plays a real embedded piece with that
/// SoundFont loaded. Kept small and recognisable (Ode to Joy).
const String soundPreviewSampleAsset =
    'assets/scores/beginner/ode_to_joy.musicxml';

/// The bundled score that lets a drum kit be heard: a rock beat on the bass
/// drum, the snare and the hi-hat (change: restyle-music-app).
const String kitPreviewSampleAsset =
    'assets/scores/beginner/rock_basique.musicxml';

/// Loads + parses [soundPreviewSampleAsset] into a playback-ready [CardPreviewScore].
/// `keepAlive` because the sample never changes AND the hub only `ref.read`s it (no
/// widget `watch`es it): an autoDispose future would be disposed + re-created on every
/// audition tick, so `valueOrNull` would stay null and nothing would ever play. Reuses
/// the injectable [notationEngineProvider] so it is testable without the native library.
@Riverpod(keepAlive: true)
Future<CardPreviewScore> soundPreviewSample(Ref ref) =>
    _loadSample(ref, soundPreviewSampleAsset);

/// The same as [soundPreviewSample], for a drum kit.
@Riverpod(keepAlive: true)
Future<CardPreviewScore> kitPreviewSample(Ref ref) =>
    _loadSample(ref, kitPreviewSampleAsset);

Future<CardPreviewScore> _loadSample(Ref ref, String asset) async {
  final data = await rootBundle.load(asset);
  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final document = await ref.read(notationEngineProvider).parse(bytes);
  final derived = notationToTimedNotes(document);
  return CardPreviewScore(
    notes: derived.notes,
    rests: derived.rests,
    songEndMs: derived.songEndMs,
    bpm: derived.bpm,
    keyFifths: document.attributes.keyFifths,
    measureKeyFifths: derived.measureKeyFifths,
    measureTimes: derived.measureTimes,
    beats: openingTimeOf(document).beats,
    beatType: openingTimeOf(document).beatType,
    measureStartMs: derived.measureStartMs,
    startMs: effectiveStartMs(derived.notes),
    isPercussion: derived.isPercussion,
  );
}
