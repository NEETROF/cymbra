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
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/points_screen.dart';
import 'package:music/screens/soundfonts_screen.dart';
import 'package:music/services/private_soundfont_service.dart';
import 'package:music/services/soundfont_importer.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/piano_catalog.dart';
import 'package:music/state/selected_kit.dart';
import 'package:music/state/selected_piano.dart';
import 'package:music/state/sound_audition.dart';

import '../support/localized.dart';
import '../support/soundfont_fakes.dart';
import '../support/sounds_scene.dart';

const _formats = {
  'phone': (Size(820, 440), TargetPlatform.iOS),
  'tablet': (Size(1176, 1032), TargetPlatform.iOS),
  'computer': (Size(1224, 900), TargetPlatform.macOS),
};

Future<ProviderContainer> _open(
  WidgetTester tester,
  SoundsScene scene, {
  String format = 'computer',
  double text = 1,
  Locale locale = const Locale('en'),
  Widget screen = const SoundFontsScreen(),
}) async {
  final (size, platform) = _formats[format]!;
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    ProviderScope(
      overrides: scene.overrides,
      child: localizedApp(screen, locale: locale),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(SoundFontsScreen)),
  );
}

/// Runs [body] as the platform of its format, then puts the real one back
/// before the framework checks it.
void _test(String name, Future<void> Function(WidgetTester) body) =>
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

Future<void> _menu(WidgetTester tester, String sound, String action) async {
  final button = find.byTooltip('Other actions for $sound');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
  await tester.pumpAndSettle();
}

bool _enabled(WidgetTester tester, String key) =>
    tester.widget<ButtonStyleButton>(find.byKey(Key(key))).onPressed != null;

void main() {
  for (final format in _formats.keys) {
    for (final (name, scene) in [
      ('keyboards', SoundsScene.drawnPianos),
      ('kits', SoundsScene.drawnKits),
    ]) {
      _test('$name fit on a $format, up to 130 % text, in every language', (
        tester,
      ) async {
        for (final language in ['en', 'fr', 'es', 'it']) {
          await _open(
            tester,
            scene(),
            format: format,
            text: 1.3,
            locale: Locale(language),
          );
          expect(tester.takeException(), isNull, reason: language);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }

  _test('shows the sound in use, those to choose and those to unlock', (
    tester,
  ) async {
    await _open(tester, SoundsScene.drawnPianos());
    expect(find.text('You play with'), findsOneWidget);
    expect(find.text('Upright piano'), findsNWidgets(2));
    expect(find.text('Upright Piano KW · CC0'), findsNWidgets(2));
    expect(find.text('This is your sound'), findsOneWidget);
    expect(find.text('Unlocked with your points'), findsOneWidget);
    expect(find.text('Added by you'), findsOneWidget);
    expect(find.text('Proposed by @leo · CC0'), findsOneWidget);
    expect(find.text('Alexander Holm · CC-BY 3.0'), findsOneWidget);
    expect(find.text('140 points'), findsOneWidget);
    expect(find.text('Unlock, 80 points'), findsOneWidget);
    expect(find.text('200 points, 60 to go'), findsOneWidget);
  });

  _test('the author is named, whoever proposed the sound', (tester) async {
    SoundsScene scene() => SoundsScene(
      catalogue: [
        fakeDownloadPiano(
          id: 'grand',
          label: 'Grand Piano',
          attribution: 'Zenph Studios',
          contributorCredit: 'Cymbra',
        ),
        fakeDownloadPiano(
          id: 'organ',
          label: 'Organ',
          license: 'CC0-1.0',
          attribution: ' ',
          contributorCredit: 'leo',
        ),
      ],
      shop: [shopItem('grand', 40), shopItem('organ', 20)],
    );
    await _open(tester, scene());
    expect(find.text('Zenph Studios · CC-BY 3.0'), findsOneWidget);
    expect(find.text('Proposed by @leo · CC0'), findsOneWidget);
    expect(find.textContaining('Cymbra'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, scene(), format: 'phone');
    expect(find.text('Zenph Studios, CC-BY'), findsOneWidget);
  });

  _test('a phone says the same in fewer words', (tester) async {
    await _open(tester, SoundsScene.drawnPianos(), format: 'phone');
    expect(find.text('Chosen'), findsOneWidget);
    expect(find.text('Unlocked'), findsOneWidget);
    expect(find.text('80 points'), findsOneWidget);
    expect(find.text('60 points to go'), findsOneWidget);
    expect(find.text('Alexander Holm, CC-BY'), findsOneWidget);
    expect(find.text('How to earn points'), findsNothing);
  });

  _test('an account that has every sound sees the price of each, crossed out', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester, SoundsScene.drawnPianos().allOpen());
    expect(find.text('To unlock'), findsNothing);
    final price = tester.widget<Text>(find.text('80 points'));
    expect(price.style?.decoration, TextDecoration.lineThrough);
    expect(find.bySemanticsLabel('80 points, free for you'), findsOneWidget);
    handle.dispose();
  });

  _test('without anything to unlock, that part is not there; without known '
      'points, neither are they', (tester) async {
    await _open(tester, SoundsScene(points: null));
    expect(find.text('My sounds'), findsOneWidget);
    expect(find.text('To unlock'), findsNothing);
    expect(find.textContaining('points'), findsNothing);
  });

  _test('choosing a sound makes it the one in use, per instrument', (
    tester,
  ) async {
    var c = await _open(tester, SoundsScene.drawnPianos());
    await tester.tap(find.text('Choose').last);
    await tester.pumpAndSettle();
    expect(c.read(selectedPianoProvider), 'home');
    expect(find.text('Piano de la maison'), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox());
    c = await _open(tester, SoundsScene.drawnKits());
    await tester.tap(find.text('Choose').first);
    await tester.pumpAndSettle();
    expect(c.read(selectedKitProvider), 'jazz');
    expect(c.read(selectedPianoProvider), defaultPianoId);
  });

  _test('the keyboard sounds under the fingers, and slides', (tester) async {
    final scene = SoundsScene();
    await _open(tester, scene);
    final keyboard = tester.getRect(
      find.bySemanticsLabel('Keyboard to try the sound'),
    );
    final key = keyboard.width / 14;
    final finger = await tester.startGesture(
      Offset(keyboard.left + key * .5, keyboard.bottom - 10),
    );
    await tester.pump();
    await finger.moveBy(Offset(key, 0));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(scene.audio.noteOns.map((n) => n.pitch), [48, 50]);
    expect(scene.audio.noteOffs, [48, 50]);
  });

  _test('the pieces of the kit sound, also for a screen reader', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final scene = SoundsScene(instrument: AppInstrument.drums);
    await _open(tester, scene);
    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Play Snare')));
    await tester.pumpAndSettle();
    expect(scene.audio.drumOns.map((n) => n.key), [38]);
    tester.semantics.tap(find.semantics.byLabel('Play Crash'));
    await tester.pumpAndSettle();
    expect(scene.audio.drumOns.map((n) => n.key), [38, 49]);
    handle.dispose();
  });

  _test('a sound is listened to from its card, then stopped', (tester) async {
    final scene = SoundsScene.drawnPianos();
    final c = await _open(tester, scene);
    await tester.tap(find.byTooltip('Listen to Harpsichord'));
    await tester.pumpAndSettle();
    expect(c.read(soundAuditionProvider).playingId, 'harpsichord');
    await tester.tap(find.byTooltip('Stop'));
    await tester.pumpAndSettle();
    expect(c.read(soundAuditionProvider).playingId, isNull);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Listen'));
    await tester.pump();
    await tester.pump();
    expect(c.read(soundAuditionProvider).playingId, defaultPianoId);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Stop'));
    await tester.pumpAndSettle();
  });

  _test('a sound without an example cannot be listened to; a missing one is '
      'told', (tester) async {
    final scene = SoundsScene(
      catalogue: [
        fakeDownloadPiano(id: 'mute', label: 'Mute'),
        fakeDownloadPiano(id: 'gone', label: 'Gone', hasPreview: true),
      ],
      shop: [shopItem('mute', 50), shopItem('gone', 60)],
    );
    await _open(tester, scene);
    final unavailable = find.byTooltip(
      'No preview available for this sound yet.',
    );
    expect(unavailable, findsOneWidget);
    await tester.tap(find.byTooltip('Listen to Gone'));
    await tester.pumpAndSettle();
    expect(unavailable, findsNWidgets(2));
    expect(find.byType(SnackBar), findsOneWidget);
  });

  for (final format in ['phone', 'computer']) {
    _test('unlocking on a $format: listen first, then pay', (tester) async {
      final scene = SoundsScene.drawnPianos();
      final c = await _open(tester, scene, format: format);
      await tester.tap(
        find.text(format == 'phone' ? '80 points' : 'Unlock, 80 points'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unlock the harpsichord?'), findsOneWidget);
      expect(find.text('You have 140 points'), findsOneWidget);
      expect(find.text('You will have 60 left'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sound-unlock-listen')));
      await tester.pumpAndSettle();
      expect(scene.clips.auditioned, ['harpsichord']);

      await tester.tap(find.byKey(const Key('sound-unlock')));
      await tester.pumpAndSettle();
      expect(scene.shop.redeemed, ['harpsichord']);
      expect(c.read(soundAuditionProvider).playingId, isNull);
      expect(find.byKey(const Key('reward-celebration')), findsOneWidget);
    });
  }

  _test('on a phone, a long title is written smaller and stays on one line', (
    tester,
  ) async {
    await _open(
      tester,
      SoundsScene.drawnKits(),
      format: 'phone',
      locale: const Locale('fr'),
    );
    final price = find.text('120 points');
    await tester.ensureVisible(price);
    await tester.pumpAndSettle();
    await tester.tap(price);
    await tester.pumpAndSettle();
    final title = find.textContaining('Débloquer la boîte');
    expect(tester.widget<Text>(title).style?.fontSize, 21);
    expect(tester.getSize(title).height, lessThan(40));
  });

  _test('unlocking can be put off, and a failure is told', (tester) async {
    final scene = SoundsScene(
      catalogue: [
        fakeDownloadPiano(id: 'a', label: 'Mystery', hasPreview: true),
      ],
      shop: [shopItem('a', 50)],
      points: null,
    );
    scene.shop.failRedeem = true;
    await _open(tester, scene);
    await tester.tap(find.text('Unlock, 50 points'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock “Mystery”?'), findsOneWidget);
    expect(find.textContaining('You have'), findsNothing);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unlock, 50 points'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sound-unlock')));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
  });

  _test('adding: a refused file, another one, its name', (tester) async {
    final scene = SoundsScene();
    scene.importer
      ..throwInvalid = true
      ..invalidName = 'salon.sf3';
    await _open(tester, scene);
    await tester.tap(find.byKey(const Key('sounds-add')));
    await tester.pumpAndSettle();
    expect(find.text('This file does not work'), findsOneWidget);
    expect(find.text('salon.sf3'), findsOneWidget);

    scene.importer
      ..throwInvalid = false
      ..picked = PickedSoundFont(
        bytes: Uint8List(3 * 1024 * 1024),
        suggestedLabel: 'salon',
        fileName: 'salon.sf2',
      );
    await tester.tap(find.text('Choose another file'));
    await tester.pumpAndSettle();
    expect(find.text('salon.sf2'), findsOneWidget);
    expect(find.text('3 MB'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'salon'), findsOneWidget);

    await tester.enterText(find.byType(TextField), ' ');
    await tester.pump();
    expect(_enabled(tester, 'sound-add'), isFalse);
    await tester.enterText(find.byType(TextField), 'Living room');
    // Another file does not undo the name the player wrote.
    scene.importer.picked = PickedSoundFont(
      bytes: Uint8List(10),
      suggestedLabel: 'other',
    );
    await tester.tap(find.text('Change file'));
    await tester.pumpAndSettle();
    expect(find.text('other.sf2'), findsOneWidget);
    expect(find.text('< 1 MB'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sound-add')));
    await tester.pumpAndSettle();
    expect(scene.importer.saved.single.label, 'Living room');
    expect(find.text('Living room'), findsOneWidget);
  });

  _test('renaming', (tester) async {
    await _open(tester, SoundsScene(added: [addedSound('x', 'Old name')]));
    await _menu(tester, 'Old name', 'Rename');
    await tester.enterText(find.byType(TextField), 'New name');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('New name'), findsOneWidget);
    expect(find.text('Old name'), findsNothing);
  });

  _test('deleting asks first', (tester) async {
    final scene = SoundsScene(added: [addedSound('x', 'Salon')]);
    await _open(tester, scene);
    await _menu(tester, 'Salon', 'Delete');
    expect(find.text('Delete “Salon”?'), findsOneWidget);
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(scene.importer.deleted, isEmpty);
    await _menu(tester, 'Salon', 'Delete');
    await tester.tap(find.byKey(const Key('sound-delete')));
    await tester.pumpAndSettle();
    expect(scene.importer.deleted.single.id, 'x');
    expect(find.text('Salon'), findsNothing);
  });

  _test('proposing needs the right to distribute; the answer is followed', (
    tester,
  ) async {
    final scene = SoundsScene(added: [addedSound('x', 'Salon')]);
    await _open(tester, scene);
    await _menu(tester, 'Salon', 'Propose this sound to everyone');
    expect(_enabled(tester, 'sound-propose'), isFalse);
    await tester.tap(find.text('No condition'));
    await tester.enterText(find.byType(TextField), 'Camille');
    await tester.tap(find.text('I have the right to distribute this sound.'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('sound-propose')));
    await tester.pumpAndSettle();
    expect(scene.private.proposed.single, (
      id: 'remote-x',
      license: 'CC0-1.0',
      attribution: 'Camille',
      attestation: true,
      resubmissionNote: null,
    ));
    expect(find.byType(SnackBar), findsOneWidget);

    await _menu(tester, 'Salon', 'Sounds I proposed');
    expect(find.text('Waiting for a moderator'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Other actions for Salon'));
    await tester.pumpAndSettle();
    expect(find.text('Propose this sound to everyone'), findsNothing);
  });

  _test('a refused sound is proposed again with what changed', (tester) async {
    final scene = SoundsScene(
      added: [addedSound('x', 'Salon'), addedSound('y', 'Lyon')],
      library: const [
        RemoteSoundFont(
          id: 'remote-x',
          label: 'Salon',
          sizeBytes: 1,
          proposalStatus: 'rejected',
          rejectionReason: 'too noisy',
        ),
        RemoteSoundFont(
          id: 'remote-y',
          label: 'Lyon',
          sizeBytes: 1,
          proposalStatus: 'accepted',
        ),
      ],
    );
    await _open(tester, scene, format: 'phone');
    await _menu(tester, 'Lyon', 'Sounds I proposed');
    expect(find.text('Refused: too noisy'), findsOneWidget);
    expect(find.text('Accepted, available to everyone'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await _menu(tester, 'Salon', 'Propose again');
    expect(find.text('Refused: too noisy'), findsOneWidget);
    await tester.tap(find.text('I have the right to distribute this sound.'));
    await tester.pump();
    expect(_enabled(tester, 'sound-propose'), isFalse);
    await tester.enterText(find.byType(TextField), 'Cleaned');
    await tester.pump();
    await tester.tap(find.text('By naming the author, CC BY'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('By naming the author, share alike, CC BY-SA').last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sound-propose')));
    await tester.pumpAndSettle();
    expect(scene.private.proposed.single.license, 'CC-BY-SA 4.0');
    expect(scene.private.proposed.single.resubmissionNote, 'Cleaned');
  });

  _test('a sound of someone else can be reported, locked or not; signed out, '
      'one is asked to sign in', (tester) async {
    await _open(tester, SoundsScene.drawnPianos());
    await _menu(tester, 'Felt piano', 'Report');
    final toast = find.textContaining(RegExp('sign in', caseSensitive: false));
    expect(toast, findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(toast, findsNothing);
    await tester.longPress(find.text('Harpsichord'));
    await tester.pumpAndSettle();
    expect(toast, findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    // One's own sound carries no such action.
    await tester.tap(find.byTooltip('Other actions for Piano de la maison'));
    await tester.pumpAndSettle();
    expect(find.text('Report'), findsNothing);
  });

  _test('the page about points opens from the title', (tester) async {
    await _open(tester, SoundsScene.drawnPianos());
    await tester.tap(find.text('How to earn points'));
    await tester.pumpAndSettle();
    expect(find.byType(PointsScreen), findsOneWidget);
  });

  _test('a file read after the player left waits for them to come back', (
    tester,
  ) async {
    final scene = SoundsScene();
    final reading = Completer<PickedSoundFont?>();
    scene.importer.picking = reading.future;
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await _open(
      tester,
      scene,
      screen: ValueListenableBuilder(
        valueListenable: shown,
        builder: (_, on, _) => on ? const SoundFontsScreen() : const SizedBox(),
      ),
    );
    await tester.tap(find.byKey(const Key('sounds-add')));
    shown.value = false;
    await tester.pumpAndSettle();
    reading.complete(
      PickedSoundFont(bytes: Uint8List(10), suggestedLabel: 'salon'),
    );
    await tester.pumpAndSettle();
    expect(find.text('salon.sf2'), findsNothing);

    shown.value = true;
    await tester.pumpAndSettle();
    expect(find.text('salon.sf2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sound-add')));
    await tester.pumpAndSettle();
    expect(scene.importer.saved.single.label, 'salon');

    // The next one opens as usual.
    scene.importer.picking = null;
    scene.importer.picked = PickedSoundFont(
      bytes: Uint8List(10),
      suggestedLabel: 'other',
    );
    await tester.tap(find.byKey(const Key('sounds-add')));
    await tester.pumpAndSettle();
    expect(find.text('other.sf2'), findsOneWidget);
  });

  for (final (instrument, family, message) in [
    (AppInstrument.keyboard, SoundFamily.percussion, 'This is a drum sound'),
    (AppInstrument.drums, SoundFamily.keyboard, 'This is a piano sound'),
  ]) {
    _test('from the ${instrument.name}, adding a sound of the other instrument '
        'says where it is', (tester) async {
      final scene = SoundsScene(instrument: instrument);
      scene.importer
        ..family = family
        ..picked = PickedSoundFont(
          bytes: Uint8List(10),
          suggestedLabel: 'salon',
        );
      await _open(tester, scene);
      await tester.tap(find.byKey(const Key('sounds-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sound-add')));
      await tester.pumpAndSettle();
      expect(find.textContaining(message), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(find.text('salon'), findsNothing);
    });
  }

  for (final format in _formats.keys) {
    _test('with the drums switched off, an added kit can be deleted but not '
        'chosen, on a $format', (tester) async {
      final scene = SoundsScene(
        drums: false,
        added: [addedSound('kit', 'Garage', family: SoundFamily.percussion)],
      );
      await _open(tester, scene, format: format);
      expect(find.text('Drums'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Choose'),
            )
            .onPressed,
        isNull,
      );
      await _menu(tester, 'Garage', 'Delete');
      await tester.tap(find.byKey(const Key('sound-delete')));
      await tester.pumpAndSettle();
      expect(scene.importer.deleted.single.id, 'kit');
      expect(find.text('Garage'), findsNothing);
    });
  }

  _test('choosing a sound that cannot be loaded is told', (tester) async {
    final scene = SoundsScene(
      added: [addedSound('x', 'Salon')],
      brokenFonts: {'x'},
    );
    await _open(tester, scene);
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('Choose'), findsOneWidget);
  });
}
