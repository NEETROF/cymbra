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
import 'package:music/notation/ornament_copy.dart';
import 'package:music/notation/sign_sounds.dart';
import 'package:music/painters/mini_keyboard_painter.dart';
import 'package:music/state/note_ornament.dart';

const _d = OrnamentNote(pitch: 74, diatonic: 36);
const _e = OrnamentNote(pitch: 76, diatonic: 37);
const _f = OrnamentNote(pitch: 77, diatonic: 38);

NoteOrnament _of(OrnamentKind kind) =>
    NoteOrnament(kind: kind, note: _e, above: _f, below: _d);

void main() {
  Future<OrnamentCopy> copy(String language, OrnamentKind kind) async =>
      ornamentCopy(
        await AppLocalizations.delegate.load(Locale(language)),
        _of(kind),
        solfege: language != 'en',
        frenchRe: language == 'fr',
      );

  test('the notes to play are those of the piece', () async {
    expect(
      [for (final kind in OrnamentKind.values) (await copy('fr', kind)).text],
      [
        'Alterne vite *Mi* et *Fa* pendant toute la note.',
        'Joue vite *Mi, Fa, Mi*, puis tiens Mi.',
        'Joue vite *Mi, Ré, Mi*, puis tiens Mi.',
        'Joue vite *Fa, Mi, Ré, Mi*, puis tiens Mi.',
      ],
    );
    expect(
      (await copy('en', OrnamentKind.turn)).text,
      'Quickly play *F, E, D, E*, then hold E.',
    );
    expect(
      (await copy('es', OrnamentKind.lowerMordent)).text,
      contains('*Mi, Re, Mi*'),
    );
  });

  test('the keys are said without a repeat', () async {
    expect((await copy('fr', OrnamentKind.mordent)).keys, 'Clavier : Mi et Fa');
    expect(
      (await copy('fr', OrnamentKind.turn)).keys,
      'Clavier : Mi, Fa et Ré',
    );
  });

  test('the list has the four signs, each with its own name', () async {
    final signs = [
      MusicSign.trill,
      MusicSign.mordent,
      MusicSign.lowerMordent,
      MusicSign.turn,
    ];
    expect(signs.map((s) => s.ornament!.kind), OrnamentKind.values);
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = await AppLocalizations.delegate.load(locale);
      final copies = signs
          .map((s) => signCopy(l10n, s, percussion: false))
          .toList();
      expect(copies.map((c) => c.name).toSet(), hasLength(4));
      expect(copies.map((c) => c.hint).toSet(), hasLength(4));
      expect(copies.map((c) => c.text).join(), isNot(contains('*')));
    }
  });

  test('a trill goes on, the others end on the written note, held', () {
    final trill = ornamentSounds(_of(OrnamentKind.trill));
    expect(trill.length, greaterThan(8));
    expect(trill.map((s) => s.pitch).toSet(), {76, 77});
    for (final (kind, pitches) in [
      (OrnamentKind.mordent, [76, 77, 76]),
      (OrnamentKind.lowerMordent, [76, 74, 76]),
      (OrnamentKind.turn, [77, 76, 74, 76]),
    ]) {
      final sounds = ornamentSounds(_of(kind));
      expect(sounds.map((s) => s.pitch), pitches);
      expect(sounds.last.ms, greaterThan(5 * sounds.first.ms));
    }
  });

  test('the small keyboard has seven white keys, with every note on it', () {
    List<ShownKey> keys(List<int> pitches) => [
      for (final p in pitches)
        (pitch: p, color: const Color(0xFF000000), name: '$p', nameColor: null),
    ];
    for (final pitches in [
      [76, 77],
      [83, 84],
      [84, 83],
      [71, 73, 74],
    ]) {
      final painter = MiniKeyboardPainter.around(
        keys: keys(pitches),
        textSize: 13,
      );
      expect(painter.whiteCount, 7);
      expect(painter.shows(pitches), isTrue, reason: '$pitches');
    }
  });
}
