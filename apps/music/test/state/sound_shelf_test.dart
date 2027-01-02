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
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/sound_picture_painter.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/soundfont_storage.dart';
import 'package:music/state/imported_soundfonts.dart';
import 'package:music/state/owned_sounds_store.dart';
import 'package:music/state/piano_catalog.dart';
import 'package:music/state/reward_shop_notifier.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/sound_shelf.dart';

import '../support/music_data_fakes.dart';
import '../support/soundfont_fakes.dart';
import '../support/sounds_scene.dart';

Future<(ProviderContainer, SoundShelf)> _shelf(SoundsScene scene) async {
  final c = ProviderContainer(overrides: scene.overrides);
  addTearDown(c.dispose);
  c.listen(soundShelfProvider, (_, _) {});
  c.listen(spendablePointsProvider, (_, _) {});
  await c.read(importedSoundFontsProvider.future);
  await c.read(rewardShopProvider.future);
  await pumpEventQueue();
  return (c, c.read(soundShelfProvider));
}

class _ReturningNetwork extends SteadyNetwork {
  _ReturningNetwork(this.back);

  final StreamController<void> back;

  @override
  Stream<void> get onOnline => back.stream;
}

void main() {
  test('without the prices, only the catalogue sounds on this device are '
      'listed; the others come back with the network', () async {
    final dir = Directory.systemTemp.createTempSync('sounds');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/here.sf2').writeAsBytesSync([1]);
    final back = StreamController<void>.broadcast();
    addTearDown(back.close);
    final scene = SoundsScene(
      catalogue: [
        fakeDownloadPiano(id: 'here', label: 'Here'),
        fakeDownloadPiano(id: 'far', label: 'Far'),
      ],
      added: [addedSound('x', 'X')],
      shop: [shopItem('far', 50)],
    );
    scene.shop.failList = true;
    await OwnedSoundsStore(scene.prefs).add('u1', {'here'});
    final c = ProviderContainer(
      overrides: [
        for (final o in scene.overrides)
          if (o != noDownloadedSounds) o,
        connectivityServiceProvider.overrideWithValue(_ReturningNetwork(back)),
        soundFontStorageDirProvider.overrideWith((ref) async => dir),
        canUseOnlineServicesProvider.overrideWithValue(true),
      ],
    );
    addTearDown(c.dispose);
    c.listen(soundShelfProvider, (_, _) {});
    await c.read(importedSoundFontsProvider.future);
    await pumpEventQueue();
    expect(c.read(soundShelfProvider).mine.map((s) => s.id), [
      defaultPianoId,
      'here',
      'x',
    ]);
    expect(c.read(soundShelfProvider).toUnlock, isEmpty);

    scene.shop.failList = false;
    back.add(null);
    await pumpEventQueue();
    expect(c.read(soundShelfProvider).toUnlock.map((s) => s.price), [50]);
  });

  test('sounds are split between those to choose and those to unlock, the '
      'cheapest first', () async {
    final (c, shelf) = await _shelf(SoundsScene.drawnPianos());
    expect(shelf.current.id, defaultPianoId);
    expect(shelf.mine.map((s) => s.id), [defaultPianoId, 'felt', 'home']);
    expect(shelf.toUnlock.map((s) => s.price), [80, 120, 200, 250]);
    expect(shelf.mine[1].unlocked, isTrue);
    expect(c.read(spendablePointsProvider), 140);
  });

  test('an account that has every sound sees their prices crossed out, the '
      'cheapest first; nothing is left to unlock', () async {
    final (_, shelf) = await _shelf(SoundsScene.drawnPianos().allOpen());
    expect(shelf.toUnlock, isEmpty);
    expect(shelf.mine.map((s) => s.waivedPrice), [
      null,
      60,
      80,
      120,
      200,
      250,
      null,
    ]);
    expect(shelf.mine.any((s) => s.unlocked), isFalse);
  });

  test('only the sounds of the instrument in use are there', () async {
    final (_, shelf) = await _shelf(SoundsScene.drawnKits());
    expect(shelf.current.id, defaultKitId);
    expect(
      [...shelf.mine, ...shelf.toUnlock].map((s) => s.entry.family).toSet(),
      {SoundFamily.percussion},
    );
  });

  test('a sound without a known model shows the default picture under its own '
      'name: nothing is guessed from it', () async {
    final (_, shelf) = await _shelf(
      SoundsScene(
        catalogue: [
          fakeDownloadPiano(id: 'a', label: 'Grand Piano'),
          fakeDownloadPiano(id: 'b', label: 'New one'),
          fakeDownloadPiano(id: 'c', label: 'Kit?'),
        ],
        // Not in this app yet, then one of the other instrument.
        models: {defaultPianoId: 'upright', 'b': 'theremin', 'c': 'jazz'},
      ),
    );
    for (final sound in shelf.mine.skip(1)) {
      expect(sound.model, SoundModel.upright, reason: sound.id);
      expect(sound.namedByModel, isFalse, reason: sound.id);
    }
    expect(shelf.mine.first.namedByModel, isTrue);
  });

  test('two sounds of the same model keep their own names', () async {
    final (_, shelf) = await _shelf(
      SoundsScene(
        catalogue: [
          fakeDownloadPiano(id: 'a', label: 'A'),
          fakeDownloadPiano(id: 'b', label: 'B'),
        ],
        models: {'a': 'grand', 'b': 'grand'},
      ),
    );
    final [_, a, b] = shelf.mine;
    expect([a.model, b.model], [SoundModel.grand, SoundModel.grand]);
    expect([a.namedByModel, b.namedByModel], [false, false]);
  });

  test(
    'the sounds shipped with the app have a model without the server',
    () async {
      final (c, _) = await _shelf(SoundsScene());
      expect(c.read(soundModelKeysProvider), {
        defaultPianoId: 'upright',
        defaultKitId: 'standard',
      });
    },
  );

  test('a sound takes the picture and the name the server gives it', () async {
    final (_, shelf) = await _shelf(
      SoundsScene(
        catalogue: [
          fakeDownloadPiano(id: 'a', label: 'Church Organ', model: 'organ'),
          fakeDownloadPiano(id: 'b', label: 'New one', model: 'theremin'),
        ],
      ),
    );
    final [bundled, a, b] = shelf.mine;
    expect(bundled.model, SoundModel.upright);
    expect((a.model, a.namedByModel), (SoundModel.organ, true));
    expect((b.model, b.namedByModel), (SoundModel.upright, false));
  });

  test('added sounds have a picture of their own', () async {
    final (_, shelf) = await _shelf(SoundsScene(added: [addedSound('x', 'X')]));
    expect(shelf.mine.last.model, SoundModel.home);
    expect(shelf.mine.last.added, isTrue);
  });

  test(
    'a sound nobody can obtain is left out; unknown points stay unknown',
    () async {
      final (c, shelf) = await _shelf(
        SoundsScene(
          catalogue: [
            fakeDownloadPiano(id: 'shut', label: 'Shut'),
            fakeDownloadPiano(id: 'open', label: 'Open'),
          ],
          shop: [shopItem('shut', 50, redeemable: false), shopItem('open', 50)],
          points: null,
        ),
      );
      expect(shelf.toUnlock.map((s) => s.id), ['open']);
      expect(c.read(spendablePointsProvider), isNull);
    },
  );

  test('with the drums switched off, an added kit is still there to be '
      'managed, and only that', () async {
    final kit = addedSound('kit', 'Kit', family: SoundFamily.percussion);
    final (_, off) = await _shelf(
      SoundsScene(
        added: [kit],
        drums: false,
        catalogue: [
          fakeDownloadPiano(
            id: 'jazz',
            label: 'Jazz',
            family: SoundFamily.percussion,
          ),
        ],
      ),
    );
    expect(off.mine.map((s) => s.id), [defaultPianoId, 'kit']);
    expect(off.mine.map((s) => s.usable), [true, false]);
    expect(off.mine.last.model, SoundModel.addedOf(SoundFamily.percussion));
    expect(off.current.id, defaultPianoId);

    final (_, on) = await _shelf(SoundsScene(added: [kit]));
    expect(on.mine.map((s) => s.id), [defaultPianoId]);
  });
}
