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

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/notation/ornament_copy.dart';
import 'package:music/painters/label_cache.dart';
import 'package:music/painters/mini_keyboard_painter.dart';
import 'package:music/state/note_label.dart';
import 'package:music/state/note_ornament.dart';

import '../support/test_fonts.dart';

/// The characters [file] has a glyph for: a missing one shows as a square, or in
/// the font of the system.
Set<int> _charactersOf(String file) {
  final font = ByteData.sublistView(File(file).readAsBytesSync());
  late final int cmap;
  for (var i = 0; i < font.getUint16(4); i++) {
    final entry = 12 + 16 * i;
    if (font.getUint32(entry) == 0x636D6170) cmap = font.getUint32(entry + 8);
  }
  final characters = <int>{};
  for (var i = 0; i < font.getUint16(cmap + 2); i++) {
    final table = cmap + font.getUint32(cmap + 4 + 8 * i + 4);
    if (font.getUint16(table) == 4) {
      final size = font.getUint16(table + 6);
      for (var s = 0; s < size; s += 2) {
        final last = font.getUint16(table + 14 + s);
        final first = font.getUint16(table + 16 + size + s);
        if (first == 0xFFFF) continue;
        characters.addAll([for (var c = first; c <= last; c++) c]);
      }
    } else if (font.getUint16(table) == 12) {
      for (var g = 0; g < font.getUint32(table + 12); g++) {
        final group = table + 16 + 12 * g;
        characters.addAll([
          for (
            var c = font.getUint32(group);
            c <= font.getUint32(group + 4);
            c++
          )
            c,
        ]);
      }
    }
  }
  return characters;
}

/// Every name a note can have: each step, from the double flat to the double
/// sharp.
Iterable<NoteName> get _names sync* {
  for (var degree = 0; degree < 7; degree++) {
    for (var alter = -2; alter <= 2; alter++) {
      yield NoteName(degree, alter);
    }
  }
}

void main() {
  setUpAll(loadBravura);

  final text = _charactersOf('assets/fonts/InstrumentSans.ttf');

  String missing(String words) =>
      String.fromCharCodes(words.runes.where((c) => !text.contains(c)));

  test('the text font has the accents, not the signs of music', () {
    expect(missing('Écouter ré Fa# Sib'), isEmpty);
    expect(missing('♯♭'), '♯♭');
  });

  test('a note name on a key only uses what the text font has', () {
    for (final name in _names) {
      for (final (solfege, frenchRe) in [
        (false, false),
        (true, false),
        (true, true),
      ]) {
        final label = name.label(solfege: solfege, frenchRe: frenchRe);
        expect(missing(inTextFont(label)), isEmpty, reason: label);
        final drawn = cachedLabel(label, const TextStyle(), 13, Colors.black);
        expect(missing(drawn.text!.toPlainText()), isEmpty, reason: label);
      }
    }
  });

  test(
    'neither does the explanation of an ornament, in any language',
    () async {
      // Of C, D, E… flat, natural and sharp, with neighbours altered likewise.
      const pitches = [0, 2, 4, 5, 7, 9, 11];
      OrnamentNote note(int diatonic, int alter) => OrnamentNote(
        pitch: 12 * (diatonic ~/ 7) + pitches[diatonic % 7] + alter + 12,
        diatonic: diatonic,
      );
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = await AppLocalizations.delegate.load(locale);
        for (final kind in OrnamentKind.values) {
          for (var degree = 28; degree < 35; degree++) {
            for (final alter in [-1, 0, 1]) {
              final ornament = NoteOrnament(
                kind: kind,
                note: note(degree, alter),
                above: note(degree + 1, alter),
                below: note(degree - 1, alter),
              );
              for (final solfege in [false, true]) {
                final copy = ornamentCopy(
                  l10n,
                  ornament,
                  solfege: solfege,
                  frenchRe: solfege,
                );
                expect(
                  missing('${copy.name}${copy.text}${copy.listen}${copy.keys}'),
                  isEmpty,
                  reason: copy.text,
                );
                for (final note in [ornament.note, ...ornament.neighbours]) {
                  expect(
                    missing(
                      ornamentNoteName(note, solfege: solfege, frenchRe: true),
                    ),
                    isEmpty,
                  );
                }
              }
            }
          }
        }
      }
    },
  );

  test('the small keyboard writes the signs with the text font too', () async {
    Future<Uint32List> drawn(String name) async {
      final recorder = ui.PictureRecorder();
      MiniKeyboardPainter(
        keys: [(pitch: 70, color: Colors.blue, name: name, nameColor: null)],
        textSize: 19,
      ).paint(Canvas(recorder), const Size(420, 120));
      final image = await recorder.endRecording().toImage(420, 120);
      return (await image.toByteData())!.buffer.asUint32List();
    }

    expect(await drawn('Si♭'), await drawn('Sib'));
    expect(await drawn('La♯'), await drawn('La#'));
    expect(await drawn('La♯'), isNot(await drawn('La')));
  });
}
