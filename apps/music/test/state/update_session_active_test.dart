// The updater waits for the end of a session without holding the player: the
// player must still be torn down when its screen is left, or its last notes ring
// on and the microphone stays open.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/src/rust/api/midi.dart';
import 'package:music/services/screen_wake_service.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/update_notifier.dart';
import 'package:music/widgets/keep_screen_awake.dart';

import '../support/fakes.dart';

class _NoWake implements ScreenWakeService {
  @override
  Future<void> setEnabled({required bool enabled}) async {}
}

void main() {
  testWidgets('leaving the player while it plays silences it, although the '
      'updater watches the session', (tester) async {
    final midi = FakeMidiService();
    final audio = RecordingAudioService();
    final container = ProviderContainer(
      overrides: [
        midiServiceProvider.overrideWithValue(midi),
        audioServiceProvider.overrideWithValue(audio),
        scoreSourceProvider.overrideWithValue(FakeScoreSource()),
        screenWakeServiceProvider.overrideWithValue(_NoWake()),
      ],
    );
    addTearDown(container.dispose);
    final active = <bool>[];
    // What the update listener does, at the root of the app and for its life.
    container.listen(
      updateSessionActiveProvider,
      (_, next) => active.add(next),
      fireImmediately: true,
    );
    Future<void> show(Widget child) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: child),
        ),
      );
      await tester.pump();
    }

    await show(
      KeepScreenAwake(
        child: Consumer(
          builder: (context, ref, _) {
            ref.watch(playerProvider);
            return const SizedBox();
          },
        ),
      ),
    );
    container.read(playerProvider.notifier).setPlaying(true);
    await tester.pump();
    expect(active.last, isTrue);
    final silenced = audio.allNotesOffCount;

    await show(const SizedBox());
    await tester.pump();

    expect(container.exists(playerProvider), isFalse);
    expect(audio.allNotesOffCount, greaterThan(silenced));
    expect(midi.echoModes.last, MidiEcho.off);
    expect(active.last, isFalse);
  });
}
