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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/notation/music_signs.dart';
import 'package:music/notation/sign_sounds.dart';

void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));

  List<MusicSign> listed({
    required bool percussion,
    SignGroup? only,
    String query = '',
  }) => [
    for (final (_, signs) in listSigns(
      fr,
      percussion: percussion,
      only: only,
      query: query,
    ))
      ...signs,
  ];

  test('every sign is named and explained in the four languages', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(locale);
      for (final percussion in [false, true]) {
        for (final sign in MusicSign.values) {
          final copy = signCopy(l10n, sign, percussion: percussion);
          for (final text in [copy.name, copy.hint, copy.text, copy.listen]) {
            expect(text.trim(), isNotEmpty, reason: '$locale $sign');
          }
        }
      }
    }
  });

  test('each instrument lists its own signs, each one once', () {
    final piano = listed(percussion: false);
    final drums = listed(percussion: true);
    for (final signs in [piano, drums]) {
      expect(signs.toSet(), hasLength(signs.length));
    }
    expect({...piano, ...drums}, MusicSign.values.toSet());
    expect(piano.where((sign) => sign.kitPiece != null), isEmpty);
    expect(piano, isNot(contains(MusicSign.percussionClef)));
    expect(drums.where((sign) => sign.isAccidental), isEmpty);
    expect(drums, isNot(contains(MusicSign.trebleClef)));
  });

  test('a theme lists only its signs', () {
    expect(
      listed(percussion: false, only: SignGroup.accidentals),
      SignGroup.accidentals.signs(percussion: false),
    );
    expect(
      listed(percussion: true, only: SignGroup.repeats),
      contains(MusicSign.repeatEnd),
    );
  });

  test('a search looks in the names and in the explanations', () {
    expect(
      listed(percussion: false, query: 'diese'),
      contains(MusicSign.sharp),
    );
    expect(
      listed(percussion: false, query: 'main droite'),
      contains(MusicSign.trebleClef),
    );
    expect(listed(percussion: false, query: 'xylophone'), isEmpty);
  });

  test('every sign has an example that can be heard', () {
    for (final percussion in [false, true]) {
      for (final sign in listed(percussion: percussion)) {
        final sounds = signSounds(sign, percussion: percussion);
        final notes = sounds.where((sound) => sound.pitch != null);
        expect(notes, isNotEmpty, reason: '$sign');
        var last = 0;
        for (final sound in sounds) {
          expect(sound.atMs, greaterThanOrEqualTo(last), reason: '$sign');
          last = sound.atMs;
        }
        for (final note in notes) {
          expect(note.ms, greaterThan(0), reason: '$sign');
          expect(note.velocity, inInclusiveRange(1, 127), reason: '$sign');
          expect(
            note.pitch,
            percussion ? inInclusiveRange(35, 81) : inInclusiveRange(48, 84),
            reason: '$sign',
          );
        }
      }
    }
  });

  test('the examples say what the buttons announce', () {
    List<int?> pitches(MusicSign sign, {bool percussion = false}) => [
      for (final sound in signSounds(sign, percussion: percussion))
        if (sound.pitch != null) sound.pitch,
    ];
    expect(pitches(MusicSign.sharp), [65, 66]);
    expect(pitches(MusicSign.flat), [67, 66]);
    expect(pitches(MusicSign.natural), [66, 65]);
    expect(pitches(MusicSign.trebleClef), [67]);
    expect(pitches(MusicSign.hiHatOpen, percussion: true), [42, 46]);
    // The passage is heard twice.
    final repeated = pitches(MusicSign.repeatEnd);
    expect(repeated.sublist(0, 4), repeated.sublist(4));

    final louder = [
      for (final sound in signSounds(MusicSign.crescendo, percussion: false))
        sound.velocity,
    ];
    expect(louder, [...louder]..sort());
  });

  test('a rest is counted while nothing sounds', () {
    final sounds = signSounds(MusicSign.restHalf, percussion: false);
    final [first, second] = sounds
        .where((sound) => sound.pitch != null)
        .toList();
    final silence = sounds.where(
      (sound) =>
          sound.pitch == null &&
          sound.atMs > first.atMs &&
          sound.atMs < second.atMs,
    );
    expect(silence, hasLength(2));
    expect(second.atMs - first.atMs, 3 * kSignBeatMs);
  });
}
