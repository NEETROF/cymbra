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

import 'dart:ui' show Locale;

import '../l10n/gen/app_localizations.dart';
import '../state/note_ornament.dart';
import '../state/search_text.dart';
import 'notation_help_content.dart' show notationNameStyle;
import 'ornament_copy.dart';

/// A sign of the sign list ("Lire la musique", "Lire la batterie").
///
/// Drawings: `Refonte-lire-*`, `Refonte-batterie-lire-*`.
enum MusicSign {
  whole,
  half,
  quarter,
  eighth,
  dotted,
  beamed,
  triplet,
  grace,
  trill,
  mordent,
  lowerMordent,
  turn,
  sharp,
  flat,
  natural,
  keySignature,
  restWhole,
  restHalf,
  restQuarter,
  restEighth,
  kick,
  snare,
  hiHat,
  hiHatOpen,
  crash,
  tomHigh,
  tomHiMid,
  tomLow,
  tomFloor,
  trebleClef,
  bassClef,
  cClef,
  percussionClef,

  /// Three beats a measure on the piano, four on the drums, as drawn.
  timeSignature,
  barLine,
  ledgerLine,
  tie,
  slur,
  brace,
  dot,
  octave,
  staccato,
  repeatStart,
  repeatEnd,
  firstEnding,
  secondEnding,
  measureRepeat,
  segno,
  coda,
  daCapo,
  dalSegno,
  fine,
  pianissimo,
  piano,
  mezzoPiano,
  mezzoForte,
  forte,
  fortissimo,
  crescendo,
  decrescendo,
  accent,
  sforzando;

  /// The General MIDI number of the piece this sign strikes, or null.
  int? get kitPiece => switch (this) {
    kick => 36,
    snare => 38,
    hiHat => 42,
    hiHatOpen => 46,
    crash => 49,
    tomHigh => 50,
    tomHiMid => 48,
    tomLow => 45,
    tomFloor => 41,
    _ => null,
  };

  /// The ornament this sign asks for, on the C it is drawn over, or null.
  NoteOrnament? get ornament {
    const written = OrnamentNote(pitch: 72, diatonic: 35);
    const above = OrnamentNote(pitch: 74, diatonic: 36);
    const below = OrnamentNote(pitch: 71, diatonic: 34);
    return switch (this) {
      trill => const NoteOrnament(
        kind: OrnamentKind.trill,
        note: written,
        above: above,
      ),
      mordent => const NoteOrnament(
        kind: OrnamentKind.mordent,
        note: written,
        above: above,
      ),
      lowerMordent => const NoteOrnament(
        kind: OrnamentKind.lowerMordent,
        note: written,
        below: below,
      ),
      turn => const NoteOrnament(
        kind: OrnamentKind.turn,
        note: written,
        above: above,
        below: below,
      ),
      _ => null,
    };
  }

  bool get isAccidental => this == sharp || this == flat || this == natural;
}

/// A theme of the sign list: a filter, and a heading when all are shown.
enum SignGroup {
  strike,
  notes,
  accidentals,
  rests,
  marks,
  repeats,
  dynamics;

  static List<SignGroup> of({required bool percussion}) => [
    for (final group in values)
      if (group != (percussion ? accidentals : strike)) group,
  ];

  List<MusicSign> signs({required bool percussion}) => switch (this) {
    strike => const [
      MusicSign.kick,
      MusicSign.snare,
      MusicSign.hiHat,
      MusicSign.hiHatOpen,
      MusicSign.crash,
      MusicSign.tomHigh,
      MusicSign.tomHiMid,
      MusicSign.tomLow,
      MusicSign.tomFloor,
    ],
    notes =>
      percussion
          ? const [
              MusicSign.quarter,
              MusicSign.eighth,
              MusicSign.beamed,
              MusicSign.triplet,
            ]
          : const [
              MusicSign.whole,
              MusicSign.half,
              MusicSign.quarter,
              MusicSign.eighth,
              MusicSign.dotted,
              MusicSign.beamed,
              MusicSign.triplet,
              MusicSign.grace,
              MusicSign.trill,
              MusicSign.mordent,
              MusicSign.lowerMordent,
              MusicSign.turn,
            ],
    accidentals => const [
      MusicSign.sharp,
      MusicSign.flat,
      MusicSign.natural,
      MusicSign.keySignature,
    ],
    rests => const [
      MusicSign.restWhole,
      MusicSign.restHalf,
      MusicSign.restQuarter,
      MusicSign.restEighth,
    ],
    marks =>
      percussion
          ? const [
              MusicSign.percussionClef,
              MusicSign.timeSignature,
              MusicSign.barLine,
              MusicSign.repeatStart,
              MusicSign.repeatEnd,
              MusicSign.measureRepeat,
              MusicSign.dot,
              MusicSign.accent,
            ]
          : const [
              MusicSign.trebleClef,
              MusicSign.bassClef,
              MusicSign.cClef,
              MusicSign.timeSignature,
              MusicSign.barLine,
              MusicSign.ledgerLine,
              MusicSign.tie,
              MusicSign.slur,
              MusicSign.brace,
              MusicSign.dot,
              MusicSign.octave,
              MusicSign.staccato,
            ],
    repeats => const [
      MusicSign.repeatStart,
      MusicSign.repeatEnd,
      MusicSign.firstEnding,
      MusicSign.secondEnding,
      MusicSign.measureRepeat,
      MusicSign.segno,
      MusicSign.coda,
      MusicSign.daCapo,
      MusicSign.dalSegno,
      MusicSign.fine,
    ],
    dynamics => const [
      MusicSign.pianissimo,
      MusicSign.piano,
      MusicSign.mezzoPiano,
      MusicSign.mezzoForte,
      MusicSign.forte,
      MusicSign.fortissimo,
      MusicSign.crescendo,
      MusicSign.decrescendo,
      MusicSign.accent,
      MusicSign.sforzando,
    ],
  };

  String label(AppLocalizations l10n, {required bool percussion}) =>
      switch (this) {
        strike => l10n.signGroupStrike,
        notes => l10n.signGroupNotes,
        accidentals => l10n.signGroupAccidentals,
        rests => l10n.signGroupRests,
        marks => percussion ? l10n.signGroupMarksDrums : l10n.signGroupMarks,
        repeats => l10n.signGroupRepeats,
        dynamics => l10n.signGroupDynamics,
      };

  /// The name over the group when several are listed.
  String heading(AppLocalizations l10n, {required bool percussion}) =>
      switch (this) {
        notes => l10n.signGroupNotesHeading,
        accidentals => l10n.signGroupAccidentalsHeading,
        rests => l10n.signGroupRestsHeading,
        _ => label(l10n, percussion: percussion),
      };
}

/// What the sign list says about one sign: its [name], a [hint] in a few
/// words, the explanation ([text], and a shorter one for a phone), and what the
/// button that plays it says.
typedef SignCopy = ({
  String name,
  String hint,
  String text,
  String? shortText,
  String listen,
});

/// The signs to list, by group: those of [only], or all of them, keeping the
/// ones whose words match [query].
///
/// The drums name some signs both among the marks and among the repeats or the
/// dynamics, as drawn: when several groups are listed, each sign comes once.
List<(SignGroup, List<MusicSign>)> listSigns(
  AppLocalizations l10n, {
  required bool percussion,
  SignGroup? only,
  String query = '',
}) {
  final seen = <MusicSign>{};
  return [
    for (final group in SignGroup.of(percussion: percussion))
      if (only == null || only == group)
        if ([
              for (final sign in group.signs(percussion: percussion))
                if (_matches(l10n, sign, query, percussion) && seen.add(sign))
                  sign,
            ]
            case final signs when signs.isNotEmpty)
          (group, signs),
  ];
}

bool _matches(
  AppLocalizations l10n,
  MusicSign sign,
  String query,
  bool percussion,
) {
  final copy = signCopy(l10n, sign, percussion: percussion);
  return matchesNames(query, [copy.name, copy.hint, copy.text]);
}

SignCopy signCopy(
  AppLocalizations l10n,
  MusicSign sign, {
  required bool percussion,
}) {
  SignCopy copy(
    String name,
    String hint,
    String text, {
    String? shortText,
    String? listen,
  }) => (
    name: name,
    hint: hint,
    text: text,
    shortText: shortText,
    listen: listen ?? l10n.signListen,
  );
  SignCopy note(String name, String beats) => copy(
    name,
    beats,
    percussion ? l10n.signNoteTextDrums(beats) : l10n.signNoteText(beats),
  );
  SignCopy rest(String name, String beats) =>
      copy(name, beats, l10n.signRestText(beats));
  SignCopy piece(String name, String hint) =>
      copy(name, hint, l10n.notationHelpDrumNoteBody);
  SignCopy ornament(String hint) {
    final naming = notationNameStyle(Locale(l10n.localeName));
    final copy = ornamentCopy(
      l10n,
      sign.ornament!,
      solfege: naming.solfege,
      frenchRe: naming.frenchRe,
    );
    return (
      name: copy.name,
      hint: hint,
      text: copy.text.replaceAll('*', ''),
      shortText: null,
      listen: copy.listen,
    );
  }

  SignCopy repeat(String name, String hint, String text) =>
      copy(name, hint, text, listen: l10n.signListenPassage);
  SignCopy dynamic(String name, String hint, [String? text]) => copy(
    name,
    hint,
    text ?? l10n.notationHelpDynamicsBody,
    listen: l10n.signListenDifference,
  );

  return switch (sign) {
    MusicSign.whole => note(l10n.signWholeName, l10n.notationBeats4),
    MusicSign.half => note(l10n.signHalfName, l10n.notationBeats2),
    MusicSign.quarter => note(l10n.signQuarterName, l10n.notationBeats1),
    MusicSign.eighth => note(l10n.signEighthName, l10n.notationBeatsHalf),
    MusicSign.dotted => copy(
      l10n.signDottedName,
      l10n.signDottedHint,
      l10n.notationHelpDotBody,
    ),
    MusicSign.beamed => copy(
      l10n.signBeamedName,
      l10n.signBeamedHint,
      l10n.notationHelpBeamBody,
    ),
    MusicSign.triplet => copy(
      l10n.signTripletName,
      l10n.signTripletHint,
      l10n.notationHelpTupletBody(3),
    ),
    MusicSign.grace => copy(
      l10n.signGraceName,
      l10n.signGraceHint,
      l10n.notationHelpGraceBody,
    ),
    MusicSign.trill => ornament(l10n.ornamentTrillHint),
    MusicSign.mordent => ornament(l10n.ornamentMordentHint),
    MusicSign.lowerMordent => ornament(l10n.ornamentLowerMordentHint),
    MusicSign.turn => ornament(l10n.ornamentTurnHint),
    MusicSign.sharp => copy(
      l10n.signSharpName,
      l10n.signSharpHint,
      l10n.signSharpText,
      shortText: l10n.signSharpTextShort,
      listen: l10n.signListenSharp,
    ),
    MusicSign.flat => copy(
      l10n.signFlatName,
      l10n.signFlatHint,
      l10n.signFlatText,
      shortText: l10n.signFlatTextShort,
      listen: l10n.signListenFlat,
    ),
    MusicSign.natural => copy(
      l10n.signNaturalName,
      l10n.signNaturalHint,
      l10n.notationHelpNaturalBody,
      listen: l10n.signListenNatural,
    ),
    MusicSign.keySignature => copy(
      l10n.signKeySignatureName,
      l10n.signKeySignatureHint,
      l10n.notationHelpKeySignatureBody(_drawnKey(l10n)),
    ),
    MusicSign.restWhole => rest(l10n.notationRestWhole, l10n.notationBeats4),
    MusicSign.restHalf => rest(l10n.notationRestHalf, l10n.notationBeats2),
    MusicSign.restQuarter => rest(
      l10n.notationRestQuarter,
      l10n.notationBeats1,
    ),
    MusicSign.restEighth => rest(
      l10n.notationRestEighth,
      l10n.notationBeatsHalf,
    ),
    MusicSign.kick => piece(l10n.kitPieceKick, l10n.signKickHint),
    MusicSign.snare => piece(l10n.kitPieceSnare, l10n.signSnareHint),
    MusicSign.hiHat => piece(l10n.kitPieceHiHat, l10n.signHiHatHint),
    MusicSign.hiHatOpen => copy(
      l10n.kitZoneHiHatOpen,
      l10n.signHiHatOpenHint,
      l10n.signHiHatOpenText,
      shortText: l10n.signHiHatOpenTextShort,
      listen: l10n.signListenHiHats,
    ),
    MusicSign.crash => piece(l10n.kitPieceCrash, l10n.signCrashHint),
    MusicSign.tomHigh => piece(l10n.kitPieceTomHigh, l10n.signTomHighHint),
    MusicSign.tomHiMid => piece(l10n.kitPieceTomHiMid, l10n.signTomHiMidHint),
    MusicSign.tomLow => piece(l10n.kitPieceTomLow, l10n.signTomLowHint),
    MusicSign.tomFloor => piece(
      l10n.kitPieceTomFloorLow,
      l10n.signTomFloorHint,
    ),
    MusicSign.trebleClef => copy(
      l10n.signTrebleClefName,
      l10n.signTrebleClefHint,
      l10n.signTrebleClefText,
      listen: l10n.signListenG,
    ),
    MusicSign.bassClef => copy(
      l10n.signBassClefName,
      l10n.signBassClefHint,
      l10n.notationHelpBassClefBody,
      listen: l10n.signListenF,
    ),
    MusicSign.cClef => copy(
      l10n.signCClefName,
      l10n.signCClefHint,
      l10n.notationHelpCClefBody,
      listen: l10n.signListenC,
    ),
    MusicSign.percussionClef => copy(
      l10n.signPercussionClefName,
      l10n.signPercussionClefHint,
      l10n.signPercussionClefText,
      listen: l10n.signListenPieces,
    ),
    MusicSign.timeSignature => copy(
      l10n.signTimeSignatureName,
      l10n.signTimeSignatureHint,
      l10n.notationHelpTimeSignatureBody(
        percussion ? 4 : 3,
        4,
        l10n.notationBeatUnitQuarter,
      ),
    ),
    MusicSign.barLine => copy(
      l10n.signBarLineName,
      l10n.signBarLineHint,
      l10n.notationHelpBarLineBody,
    ),
    MusicSign.ledgerLine => copy(
      l10n.signLedgerLineName,
      l10n.signLedgerLineHint,
      l10n.notationHelpLedgerLineBody,
    ),
    MusicSign.tie => copy(
      l10n.signTieName,
      l10n.signTieHint,
      l10n.notationHelpTieBody,
    ),
    MusicSign.slur => copy(
      l10n.signSlurName,
      l10n.signSlurHint,
      l10n.notationHelpSlurBody,
    ),
    MusicSign.brace => copy(
      l10n.signBraceName,
      l10n.signBraceHint,
      l10n.notationHelpBraceBody,
    ),
    MusicSign.dot => copy(
      l10n.signDotName,
      l10n.signDotHint,
      l10n.notationHelpDotBody,
    ),
    MusicSign.octave => copy(
      l10n.signOctaveName,
      l10n.signOctaveHint,
      l10n.signOctaveText,
    ),
    MusicSign.staccato => copy(
      l10n.signStaccatoName,
      l10n.signStaccatoHint,
      l10n.signStaccatoText,
    ),
    MusicSign.repeatStart => repeat(
      l10n.signRepeatStartName,
      l10n.signRepeatStartHint,
      l10n.notationHelpRepeatStartBody,
    ),
    MusicSign.repeatEnd => repeat(
      l10n.signRepeatEndName,
      l10n.signRepeatEndHint,
      l10n.signRepeatEndText,
    ),
    MusicSign.firstEnding => repeat(
      l10n.signFirstEndingName,
      l10n.signFirstEndingHint,
      l10n.notationHelpVoltaBody,
    ),
    MusicSign.secondEnding => repeat(
      l10n.signSecondEndingName,
      l10n.signSecondEndingHint,
      l10n.notationHelpVoltaBody,
    ),
    MusicSign.measureRepeat => repeat(
      l10n.signMeasureRepeatName,
      l10n.signMeasureRepeatHint,
      l10n.notationHelpMeasureRepeatBody,
    ),
    MusicSign.segno => repeat(
      l10n.signSegnoName,
      l10n.signSegnoHint,
      l10n.notationHelpSegnoBody,
    ),
    MusicSign.coda => repeat(
      l10n.signCodaName,
      l10n.signCodaHint,
      l10n.notationHelpCodaBody,
    ),
    MusicSign.daCapo => repeat(
      l10n.signDaCapoName,
      l10n.signDaCapoHint,
      l10n.notationHelpJumpBody,
    ),
    MusicSign.dalSegno => repeat(
      l10n.signDalSegnoName,
      l10n.signDalSegnoHint,
      l10n.notationHelpJumpBody,
    ),
    MusicSign.fine => repeat(
      l10n.signFineName,
      l10n.signFineHint,
      l10n.notationHelpJumpBody,
    ),
    MusicSign.pianissimo => dynamic(
      l10n.signPianissimoName,
      l10n.signPianissimoHint,
    ),
    MusicSign.piano => dynamic(l10n.signPianoName, l10n.signPianoHint),
    MusicSign.mezzoPiano => dynamic(
      l10n.signMezzoPianoName,
      l10n.signMezzoPianoHint,
    ),
    MusicSign.mezzoForte => dynamic(
      l10n.signMezzoForteName,
      l10n.signMezzoForteHint,
    ),
    MusicSign.forte => dynamic(l10n.signForteName, l10n.signForteHint),
    MusicSign.fortissimo => dynamic(
      l10n.signFortissimoName,
      l10n.signFortissimoHint,
    ),
    MusicSign.crescendo => dynamic(
      l10n.signCrescendoName,
      l10n.signCrescendoHint,
      l10n.signCrescendoText,
    ),
    MusicSign.decrescendo => dynamic(
      l10n.signDecrescendoName,
      l10n.signDecrescendoHint,
      l10n.signDecrescendoText,
    ),
    MusicSign.accent => dynamic(
      l10n.signAccentName,
      percussion ? l10n.signSforzandoHint : l10n.signAccentHint,
      l10n.signAccentText,
    ),
    MusicSign.sforzando => dynamic(
      l10n.signSforzandoName,
      l10n.signSforzandoHint,
      l10n.signSforzandoText,
    ),
  };
}

/// The key of the two sharps drawn for the key signature.
String _drawnKey(AppLocalizations l10n) => switch (l10n.localeName) {
  'en' => 'D',
  'fr' => 'ré',
  _ => 're',
};
