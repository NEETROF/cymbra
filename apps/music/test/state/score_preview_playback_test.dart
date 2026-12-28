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

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/score_preview_service.dart';
import 'package:music/services/sound_clip_player.dart';
import 'package:music/services/wav_duration.dart';
import 'package:music/state/score_preview_playback.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/usage_tracking_notifier.dart';

/// A 44-byte header + [ms] of silence (mono 16-bit 44.1 kHz).
Uint8List wav({int ms = 10}) {
  const sampleRate = 44100;
  final frames = sampleRate * ms ~/ 1000;
  final data = ByteData(44 + frames * 2);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 36 + frames * 2, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  data.setUint32(40, frames * 2, Endian.little);
  return data.buffer.asUint8List();
}

class _FakePreview implements ScorePreviewService {
  _FakePreview({this.exists = const {}, this.error});
  final Set<String> exists;
  final Object? error;
  final List<String> fetched = [];

  @override
  Future<Uint8List?> fetchClip(String catalogId) async {
    fetched.add(catalogId);
    if (error != null) throw error!;
    return exists.contains(catalogId) ? wav() : null;
  }
}

class _FakeClipPlayer implements SoundClipPlayer {
  final List<int> played = [];
  int stops = 0;

  @override
  Future<void> play(Uint8List bytes) async => played.add(bytes.length);

  @override
  Future<void> stop() async => stops++;
}

ProviderContainer _container({_FakePreview? preview, _FakeClipPlayer? player}) {
  final c = ProviderContainer(
    overrides: [
      scorePreviewServiceProvider.overrideWithValue(
        preview ?? _FakePreview(exists: const {'x'}),
      ),
      soundClipPlayerProvider.overrideWithValue(player ?? _FakeClipPlayer()),
      canUseOnlineServicesProvider.overrideWithValue(false),
      usageCollectionKillSwitchProvider.overrideWithValue(false),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('wavDuration reads the canonical header', () {
    expect(wavDuration(wav(ms: 10)), const Duration(milliseconds: 10));
    expect(wavDuration(wav(ms: 1500)), const Duration(milliseconds: 1500));
    expect(wavDuration(Uint8List(10)), isNull);
    expect(wavDuration(Uint8List.fromList(List.filled(60, 0))), isNull);
  });

  test('a clip plays once, and is kept for the next time', () async {
    final preview = _FakePreview(exists: const {'x'});
    final player = _FakeClipPlayer();
    final c = _container(preview: preview, player: player);
    c.listen(scorePreviewPlaybackProvider, (_, _) {});
    final playback = c.read(scorePreviewPlaybackProvider.notifier);
    await playback.toggle('x');
    // The 10 ms clip ends by itself.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(player.stops, 1);
    expect(c.read(scorePreviewPlaybackProvider).playingId, isNull);
    await playback.toggle('x');
    expect(preview.fetched, ['x']);
    expect(player.played, hasLength(2));
    await playback.stop();
  });

  test('a clip that does not exist is remembered, a failure is told', () async {
    final c = _container(preview: _FakePreview(exists: const {}));
    await c.read(scorePreviewPlaybackProvider.notifier).toggle('x');
    expect(c.read(scorePreviewPlaybackProvider).missing, contains('x'));
    expect(c.read(scorePreviewPlaybackProvider).playingId, isNull);

    final c2 = _container(preview: _FakePreview(error: Exception('boom')));
    await c2.read(scorePreviewPlaybackProvider.notifier).toggle('x');
    expect(c2.read(scorePreviewPlaybackProvider).errorSeq, 1);
    expect(c2.read(scorePreviewPlaybackProvider).loadingId, isNull);
  });

  test(
    'one clip at a time; stop() silences and toggle() stops the same id',
    () async {
      final preview = _FakePreview(exists: const {'a', 'b'});
      final player = _FakeClipPlayer();
      final c = _container(preview: preview, player: player);
      final n = c.read(scorePreviewPlaybackProvider.notifier);
      await n.toggle('a');
      expect(c.read(scorePreviewPlaybackProvider).playingId, 'a');
      await n.toggle('b');
      expect(c.read(scorePreviewPlaybackProvider).playingId, 'b');
      expect(player.stops, 1, reason: 'a was stopped before b started');
      await n.toggle('b');
      expect(c.read(scorePreviewPlaybackProvider).playingId, isNull);
      expect(player.stops, 2);
      await n.stop();
      expect(player.stops, 2, reason: 'nothing to stop');
    },
  );
}
