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
import 'package:music/notation/notation_help_content.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/state/note_ornament.dart';

/// One descriptor per SymbolKind, so the totality assertion covers every kind a
/// painter can record.
const _oneOfEachKind = <SymbolDescriptor>[
  SymbolDescriptor.note(pitch: 60),
  SymbolDescriptor.note(pitch: 71, noteType: 'eighth', isGrace: true),
  SymbolDescriptor.rest(),
  SymbolDescriptor.accidental(token: 'sharp'),
  SymbolDescriptor.clef(sign: 'G'),
  SymbolDescriptor.keySignature(fifths: 2),
  SymbolDescriptor.timeSignature(beats: 4, beatType: 4),
  SymbolDescriptor.augmentationDot(),
  SymbolDescriptor.stem(),
  SymbolDescriptor.flag(),
  SymbolDescriptor.beam(),
  SymbolDescriptor.ledgerLine(),
  SymbolDescriptor.barLine(),
  SymbolDescriptor.tie(),
  SymbolDescriptor.slur(),
  SymbolDescriptor.tuplet(actual: 3),
  SymbolDescriptor.brace(),
  SymbolDescriptor.dynamics(token: 'mf'),
  SymbolDescriptor.repeatBarline(forward: true),
  SymbolDescriptor.volta(label: '1.'),
  SymbolDescriptor.measureRepeat(),
  SymbolDescriptor.segno(),
  SymbolDescriptor.coda(),
  SymbolDescriptor.jump(words: 'D.C. al Fine'),
  SymbolDescriptor.openHiHat(),
  SymbolDescriptor.ornament(
    ornament: NoteOrnament(
      kind: OrnamentKind.trill,
      note: OrnamentNote(pitch: 78, diatonic: 38),
      above: OrnamentNote(pitch: 79, diatonic: 39),
    ),
  ),
];

void main() {
  test('_oneOfEachKind truly covers every SymbolKind', () {
    expect(
      _oneOfEachKind.map((d) => d.kind).toSet().length,
      SymbolKind.values.length,
    );
  });

  for (final code in AppLocalizations.supportedLocales.map(
    (l) => l.languageCode,
  )) {
    group('locale "$code"', () {
      late AppLocalizations l10n;
      late bool solfege;
      late bool frenchRe;

      setUp(() async {
        final locale = Locale(code);
        l10n = await AppLocalizations.delegate.load(locale);
        final style = notationNameStyle(locale);
        solfege = style.solfege;
        frenchRe = style.frenchRe;
      });

      test('every symbol kind has non-empty title and body', () {
        for (final d in _oneOfEachKind) {
          final help = notationHelpFor(
            l10n,
            d,
            solfege: solfege,
            frenchRe: frenchRe,
          );
          expect(help.title.trim(), isNotEmpty, reason: '${d.kind} title');
          expect(help.body.trim(), isNotEmpty, reason: '${d.kind} body');
        }
      });

      test('a percussion staff is explained as a KIT, not as pitches', () {
        // The defect this pins: the help was written for a piano staff, so a
        // drum score explained its ‖ clef as a treble clef and its strokes as
        // pitches ("C♯3: 1 beat"), which is not a simplification — it is
        // false, and it teaches a beginner the wrong thing about the symbol
        // they just asked about.
        final clef = notationHelpFor(
          l10n,
          const SymbolDescriptor.clef(sign: 'percussion'),
          solfege: solfege,
          frenchRe: frenchRe,
          drumPieceName: (_) => 'Hi-hat',
        );
        final treble = notationHelpFor(
          l10n,
          const SymbolDescriptor.clef(sign: 'G'),
          solfege: solfege,
          frenchRe: frenchRe,
        );
        expect(clef.title, isNot(treble.title));
        expect(clef.body, isNot(treble.body));

        const note = SymbolDescriptor.note(
          pitch: 42,
          noteType: 'quarter',
          dots: 0,
        );
        final stroke = notationHelpFor(
          l10n,
          note,
          solfege: solfege,
          frenchRe: frenchRe,
          drumPieceName: (_) => 'Hi-hat',
        );
        final pitched = notationHelpFor(
          l10n,
          note,
          solfege: solfege,
          frenchRe: frenchRe,
        );
        expect(stroke.title, contains('Hi-hat'));
        expect(stroke.title, isNot(pitched.title));
        expect(stroke.body, isNot(pitched.body));
        // The piece names the note, so its own pitch name never appears.
        expect(
          stroke.title,
          isNot(
            contains(
              notationPitchName(42, solfege: solfege, frenchRe: frenchRe),
            ),
          ),
        );
      });

      test('the drum glossary drops what only a pitched staff has', () {
        final keyboard = notationGlossarySamplesFor(percussion: false);
        final drums = notationGlossarySamplesFor(percussion: true);
        // A drum staff carries no pitch, so these are absent from it, not
        // "advanced": listing them teaches symbols the score will never show.
        expect(
          drums.any(
            (d) =>
                d.kind == SymbolKind.accidental ||
                d.kind == SymbolKind.keySignature ||
                d.kind == SymbolKind.ledgerLine ||
                d.kind == SymbolKind.brace,
          ),
          isFalse,
        );
        // …and it opens on its OWN clef, not on a G or an F.
        final clefs = drums.whereType<ClefSymbol>().toList();
        expect(clefs, hasLength(1));
        expect(clefs.single.sign, 'percussion');
        expect(
          keyboard.whereType<ClefSymbol>().map((c) => c.sign),
          containsAll(<String>['G', 'F']),
        );
        // Everything else — rests, beams, repeats, dynamics — is shared.
        expect(drums.any((d) => d.kind == SymbolKind.rest), isTrue);
        expect(drums.any((d) => d.kind == SymbolKind.repeatBarline), isTrue);
      });

      test('the percussion clef needs no kit to be explained', () {
        // A clef is a clef: the percussion sign is recognised from the symbol
        // itself, so the Partition's preview (which has no kit to hand) still
        // explains it correctly.
        final help = notationHelpFor(
          l10n,
          const SymbolDescriptor.clef(sign: 'percussion'),
          solfege: solfege,
          frenchRe: frenchRe,
        );
        expect(help.title.trim(), isNotEmpty);
        expect(help.title, l10n.notationHelpPercussionClefTitle);
      });

      test('each accidental token has distinct help', () {
        String title(String token) => notationHelpFor(
          l10n,
          SymbolDescriptor.accidental(token: token),
          solfege: solfege,
          frenchRe: frenchRe,
        ).title;
        final titles = {
          title('sharp'),
          title('flat'),
          title('natural'),
          title('double-sharp'),
          title('flat-flat'),
        };
        expect(titles.length, 5);
      });

      test('an empty key signature reads differently from a keyed one', () {
        String body(int fifths) => notationHelpFor(
          l10n,
          SymbolDescriptor.keySignature(fifths: fifths),
          solfege: solfege,
          frenchRe: frenchRe,
        ).body;
        expect(body(0), isNot(equals(body(3))));
      });

      test('a grace note reads as an ornament, not as a held note', () {
        NotationHelp helpOf(SymbolDescriptor d) =>
            notationHelpFor(l10n, d, solfege: solfege, frenchRe: frenchRe);
        final grace = helpOf(
          const SymbolDescriptor.note(
            pitch: 71,
            noteType: 'eighth',
            isGrace: true,
          ),
        );
        final plain = helpOf(
          const SymbolDescriptor.note(pitch: 71, noteType: 'eighth'),
        );
        // Dedicated copy, and it never quotes the eighth's hold duration.
        expect(grace.title, isNot(equals(plain.title)));
        expect(grace.body, isNot(equals(plain.body)));
        // The grace symbol is browsable from the glossary too.
        expect(
          notationGlossarySamples.any((d) => d is NoteSymbol && d.isGrace),
          isTrue,
        );
      });

      test('a clef change is explained as a change to the new clef', () {
        final bodies = <String>{};
        for (final sign in ['G', 'F', 'C']) {
          NotationHelp help({required bool isChange}) => notationHelpFor(
            l10n,
            SymbolDescriptor.clef(sign: sign, isChange: isChange),
            solfege: solfege,
            frenchRe: frenchRe,
          );
          final head = help(isChange: false);
          final change = help(isChange: true);
          expect(change.title, l10n.notationHelpClefChangeTitle);
          expect(change.title, isNot(head.title));
          // The body names the clef that takes over.
          expect(change.body.toLowerCase(), contains(head.title.toLowerCase()));
          bodies.add(change.body);
        }
        expect(bodies, hasLength(3));
      });

      test('the glossary shares the on-staff help for the same symbol', () {
        const sample = SymbolDescriptor.clef(sign: 'F');
        final direct = notationHelpFor(
          l10n,
          sample,
          solfege: solfege,
          frenchRe: frenchRe,
        );
        // notationGlossarySamples feeds the glossary; the same lookup is used.
        expect(notationGlossarySamples, contains(sample));
        final viaGlossary = notationHelpFor(
          l10n,
          notationGlossarySamples.firstWhere((d) => d == sample),
          solfege: solfege,
          frenchRe: frenchRe,
        );
        expect(viaGlossary, equals(direct));
      });
    });
  }

  group('duration & rest naming (English)', () {
    late AppLocalizations l10n;
    setUp(() async {
      l10n = await AppLocalizations.delegate.load(const Locale('en'));
    });

    NotationHelp help(SymbolDescriptor d) =>
        notationHelpFor(l10n, d, solfege: false, frenchRe: false);

    test('a note ends with its pitch and duration in beats', () {
      // C6 (MIDI 84), a quarter note → "1 beat".
      final h = help(
        const SymbolDescriptor.note(pitch: 84, noteType: 'quarter'),
      );
      expect(h.title, contains('C6'));
      expect(h.body, contains('C6'));
      expect(h.body, contains('1 beat'));
    });

    test('a dotted half note reads three beats', () {
      final h = help(
        const SymbolDescriptor.note(pitch: 60, noteType: 'half', dots: 1),
      );
      expect(h.body, contains('3 beats'));
    });

    test('a note without a known type shows no duration suffix', () {
      final h = help(const SymbolDescriptor.note(pitch: 60));
      expect(h.body, equals(l10n.notationHelpNoteBody));
    });

    test('rests are named and dated by their value', () {
      final half = help(const SymbolDescriptor.rest(noteType: 'half'));
      expect(half.title, 'Half rest');
      expect(half.body, contains('2 beats'));
      final quarter = help(const SymbolDescriptor.rest(noteType: 'quarter'));
      expect(quarter.title, 'Quarter rest');
      expect(quarter.body, contains('1 beat'));
      // The half rest and the quarter rest are clearly distinguished.
      expect(half.title, isNot(equals(quarter.title)));
    });

    test('an unknown rest falls back to the generic title/body', () {
      final h = help(const SymbolDescriptor.rest());
      expect(h.title, l10n.notationHelpRestTitle);
      expect(h.body, l10n.notationHelpRestBody);
    });

    test('the time signature names the note the bottom number stands for', () {
      final h = help(
        const SymbolDescriptor.timeSignature(beats: 4, beatType: 4),
      );
      expect(h.body, contains('quarter note'));
      final sixEight = help(
        const SymbolDescriptor.timeSignature(beats: 6, beatType: 8),
      );
      expect(sixEight.body, contains('eighth note'));
    });
  });

  test('note names use letters in English and solfège elsewhere', () {
    // C4 is MIDI 60.
    expect(notationPitchName(60, solfege: false, frenchRe: false), 'C4');
    expect(notationPitchName(60, solfege: true, frenchRe: true), 'Do4');
    // A sharp/black key spells with ♯.
    expect(notationPitchName(61, solfege: false, frenchRe: false), 'C♯4');
  });
}
