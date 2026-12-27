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

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/imported_soundfonts.dart';
import 'package:music/state/piano_catalog.dart';
import 'package:music/state/player_data.dart' show TimedNote;
import 'package:music/state/reward_shop_notifier.dart';
import 'package:music/state/selected_piano.dart';
import 'package:music/state/sound_audition.dart';
import 'package:music/state/sound_shelf.dart';

import '../support/sounds_scene.dart';

const _note = TimedNote(pitch: 64, startMs: 20, durationMs: 60, staff: 1);

class _Rig {
  _Rig(this.scene, this.c);

  final SoundsScene scene;
  final ProviderContainer c;

  SoundAudition get notifier => c.read(soundAuditionProvider.notifier);
  SoundAuditionState get state => c.read(soundAuditionProvider);

  /// Files put in the synthesizer, in order.
  List<String> get loads => [
    for (final call in scene.audio.calls)
      if (call.startsWith('load')) call.substring(call.indexOf(':') + 1),
  ];

  ShelfSound sound(String id) {
    final shelf = c.read(soundShelfProvider);
    return [...shelf.mine, ...shelf.toUnlock].firstWhere((s) => s.id == id);
  }
}

Future<_Rig> _open(WidgetTester tester, SoundsScene scene) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: scene.overrides,
      child: Consumer(
        builder: (context, ref, _) {
          ref
            ..watch(soundShelfProvider)
            ..watch(soundAuditionProvider);
          return const SizedBox();
        },
      ),
    ),
  );
  final c = ProviderScope.containerOf(tester.element(find.byType(SizedBox)));
  await c.read(importedSoundFontsProvider.future);
  await c.read(rewardShopProvider.future);
  await tester.pump();
  await tester.pump();
  return _Rig(scene, c);
}

String _path(String id) => '/fake/soundfonts/$id.sf2';

void main() {
  testWidgets('an example plays on the synthesizer, lights its keys, plays '
      'again, and gives the chosen sound back', (tester) async {
    final rig = await _open(
      tester,
      SoundsScene(
        added: [addedSound('x', 'X')],
        sample: soundSample(notes: const [_note], endMs: 120),
      ),
    );
    await rig.notifier.toggle(rig.sound('x'));
    expect(rig.state.playingId, 'x');
    expect(rig.loads.last, _path('x'));

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 30));
    expect(rig.scene.audio.noteOns.map((n) => n.pitch), [64]);
    expect(rig.state.sounding, {64});
    await tester.pump(const Duration(milliseconds: 60));
    expect(rig.state.sounding, isEmpty);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(rig.scene.audio.noteOns.length, 2);

    await rig.notifier.toggle(rig.sound('x'));
    await tester.pump();
    expect(rig.state.playingId, isNull);
    expect(rig.loads.last, _path(defaultPianoId));
  });

  testWidgets('a locked sound is heard through its clip, never downloaded', (
    tester,
  ) async {
    final rig = await _open(tester, SoundsScene.drawnPianos());
    await rig.notifier.toggle(rig.sound('grand'));
    expect(rig.scene.clips.auditioned, ['grand']);
    expect(rig.state.playingId, 'grand');
    expect(rig.scene.fonts.resolved.map((e) => e.id), isNot(contains('grand')));

    // Another example takes over.
    await rig.notifier.toggle(rig.sound('felt'));
    expect(rig.scene.clips.stopCalls, 1);
    expect(rig.state.playingId, 'felt');
    rig.notifier.stop();
    await tester.pump();
  });

  testWidgets('a clip that is missing, or that fails, is told', (tester) async {
    final scene = SoundsScene.drawnPianos()..withClip.remove('organ');
    final rig = await _open(tester, scene);
    await rig.notifier.toggle(rig.sound('organ'));
    expect(rig.state.cue, SoundAuditionCue.noExample);
    expect(rig.state.withoutExample, {'organ'});
    expect(rig.state.cueSeq, 1);
    expect(rig.state.playingId, isNull);
  });

  testWidgets('a sound that cannot be loaded is told', (tester) async {
    final rig = await _open(
      tester,
      SoundsScene(added: [addedSound('x', 'X')], brokenFonts: {'x'}),
    );
    await rig.notifier.toggle(rig.sound('x'));
    expect(rig.state.cue, SoundAuditionCue.failed);
    expect(rig.state.playingId, isNull);
  });

  testWidgets('keys sound while held, with the piano the app already plays', (
    tester,
  ) async {
    final rig = await _open(tester, SoundsScene());
    await rig.notifier.press(60);
    await rig.notifier.press(60);
    expect(rig.scene.audio.noteOns.map((n) => n.pitch), [60]);
    expect(rig.state.sounding, {60});
    rig.notifier
      ..release(60)
      ..release(60);
    expect(rig.scene.audio.noteOffs, [60]);
    expect(rig.state.sounding, isEmpty);
    expect(rig.loads, isEmpty);
  });

  testWidgets('touching the instrument ends the example of another sound', (
    tester,
  ) async {
    final rig = await _open(tester, SoundsScene(added: [addedSound('x', 'X')]));
    await rig.notifier.toggle(rig.sound('x'));
    await rig.notifier.press(60);
    expect(rig.state.playingId, isNull);
    expect(rig.loads.last, _path(defaultPianoId));
    expect(rig.scene.audio.noteOns.map((n) => n.pitch), [60]);
    rig.notifier.release(60);
  });

  testWidgets('a kit is loaded at once and sounds as drums; the piano comes '
      'back on leaving', (tester) async {
    final rig = await _open(
      tester,
      SoundsScene(
        instrument: AppInstrument.drums,
        kitSample: soundSample(
          percussion: true,
          endMs: 500,
          notes: const [
            TimedNote(pitch: 36, startMs: 20, durationMs: 30, staff: 1),
          ],
        ),
      ),
    );
    expect(rig.loads, [_path(defaultKitId)]);
    final hit = rig.notifier.press(38);
    rig.notifier.release(38);
    await hit;
    expect(rig.scene.audio.drumOns.map((n) => n.key), [38]);

    await rig.notifier.toggle(rig.sound(defaultKitId));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pump(const Duration(milliseconds: 60));
    expect(rig.scene.audio.drumOns.map((n) => n.key), [38, 36]);
    expect(rig.scene.audio.drumOffs, contains(36));
    expect(rig.scene.audio.noteOns, isEmpty);

    await tester.pumpWidget(const Placeholder());
    await tester.pumpAndSettle();
    expect(rig.loads.last, _path(defaultPianoId));
  });

  testWidgets('choosing a sound ends the example', (tester) async {
    final rig = await _open(tester, SoundsScene(added: [addedSound('x', 'X')]));
    await rig.notifier.toggle(rig.sound(defaultPianoId));
    expect(rig.state.playingId, defaultPianoId);
    await rig.c.read(selectedPianoProvider.notifier).select('x');
    await tester.pump();
    expect(rig.state.playingId, isNull);
    expect(rig.loads.last, _path('x'));
  });

  testWidgets('after an example that fails, the keys play the chosen sound', (
    tester,
  ) async {
    final rig = await _open(
      tester,
      SoundsScene(
        added: [addedSound('a', 'A'), addedSound('x', 'X')],
        brokenFonts: {'x'},
      ),
    );
    await rig.notifier.toggle(rig.sound('a'));
    expect(rig.loads.last, _path('a'));
    await rig.notifier.toggle(rig.sound('x'));
    await tester.pump();
    expect(rig.state.cue, SoundAuditionCue.failed);
    expect(rig.loads.last, _path(defaultPianoId));

    // Also when the player moved on before the failure was known.
    await rig.notifier.toggle(rig.sound('a'));
    final failing = rig.notifier.toggle(rig.sound('x'));
    rig.notifier.stop();
    await failing;
    await rig.notifier.press(60);
    expect(rig.loads.last, _path(defaultPianoId));
    rig.notifier.release(60);
  });

  testWidgets('touching the keys while an example loads is not a failure', (
    tester,
  ) async {
    final rig = await _open(tester, SoundsScene(added: [addedSound('x', 'X')]));
    // Something else than the piano was heard before.
    await rig.notifier.toggle(rig.sound('x'));
    await rig.notifier.toggle(rig.sound('x'));
    final loading = rig.notifier.toggle(rig.sound('x'));
    await rig.notifier.press(60);
    await loading;
    expect(rig.state.cue, isNull);
    expect(rig.state.playingId, isNull);
    expect(rig.loads.last, _path(defaultPianoId));
    rig.notifier.release(60);
  });

  testWidgets('a clip still on its way is called off by the next one, and by '
      'the keys', (tester) async {
    final rig = await _open(tester, SoundsScene.drawnPianos());
    final first = rig.notifier.toggle(rig.sound('grand'));
    final second = rig.notifier.toggle(rig.sound('organ'));
    expect(rig.scene.clips.stopCalls, 1);
    await first;
    await second;
    expect(rig.state.playingId, 'organ');
    expect(rig.scene.clips.stopCalls, 1);

    final third = rig.notifier.toggle(rig.sound('grand'));
    await rig.notifier.press(60);
    await third;
    expect(rig.scene.clips.stopCalls, 3);
    expect(rig.state.playingId, isNull);
    rig.notifier.release(60);
  });

  testWidgets('choosing a sound that cannot be loaded is told, for a piano and '
      'for a kit', (tester) async {
    var rig = await _open(
      tester,
      SoundsScene(
        added: [addedSound('x', 'X'), addedSound('y', 'Y')],
        brokenFonts: {'x'},
      ),
    );
    await rig.notifier.choose(rig.sound('y'));
    expect(rig.state.cue, isNull);
    await rig.notifier.choose(rig.sound('x'));
    expect(rig.state.cue, SoundAuditionCue.failed);
    expect(rig.c.read(selectedPianoProvider), defaultPianoId);

    await tester.pumpWidget(const SizedBox());
    rig = await _open(
      tester,
      SoundsScene(
        instrument: AppInstrument.drums,
        added: [
          addedSound('x', 'X', family: SoundFamily.percussion),
          addedSound('y', 'Y', family: SoundFamily.percussion),
        ],
        brokenFonts: {'x'},
      ),
    );
    await rig.notifier.choose(rig.sound('y'));
    expect(rig.state.cue, isNull);
    await rig.notifier.choose(rig.sound('x'));
    expect(rig.state.cueSeq, 1);
    expect(rig.state.cue, SoundAuditionCue.failed);
    // Asked for once: the message does not wait for a second try.
    expect(rig.scene.fonts.resolved.where((e) => e.id == 'x').length, 1);
  });
}
