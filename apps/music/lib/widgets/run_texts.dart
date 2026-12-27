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

import '../l10n/gen/app_localizations.dart';
import '../state/drum_kit.dart';
import '../state/note_label.dart';
import '../state/player_data.dart';
import '../state/run_review.dart';
import '../state/session_summary.dart';
import 'kit_piece_labels.dart';
import 'reading_aid.dart';

/// What the end-of-piece screens say about a run, in the player's language.
class RunTexts {
  RunTexts(BuildContext context)
    : l10n = AppLocalizations.of(context),
      _naming = namingConventionOf(context);

  final AppLocalizations l10n;
  final ({bool solfege, bool frenchRe}) _naming;

  String percent(num value) => l10n.summaryPercent(value.round());

  String side(double ms) => ms < 0 ? 'early' : 'late';

  String tendency(double ms) =>
      l10n.summaryTendency(ms.abs().round(), side(ms));

  /// "a, b and c".
  String list(List<String> items) => items.length < 2
      ? items.join()
      : l10n.listAnd(items.sublist(0, items.length - 1).join(', '), items.last);

  String measures(PracticePassage p) => p.first == p.last
      ? l10n.measureNumber(p.first + 1)
      : (p.last == p.first + 1
            ? l10n.measuresPair(p.first + 1, p.last + 1)
            : l10n.measuresFromTo(p.first + 1, p.last + 1));

  String practise(PracticePassage p) => p.first == p.last
      ? l10n.practiseOne(p.first + 1)
      : l10n.practisePair(p.first + 1, p.last + 1);

  /// The kinds of mistakes of a passage, or of the whole piece.
  String details(({Map<MistakeKind, int> written, int excess}) redo) {
    String? words(MistakeKind kind) {
      final count = redo.written[kind] ?? 0;
      return count == 0
          ? null
          : switch (kind) {
              MistakeKind.missed => l10n.summaryDetailMissed(count),
              MistakeKind.early => l10n.summaryDetailEarly(count),
              MistakeKind.late => l10n.summaryDetailLate(count),
              MistakeKind.wrong => l10n.summaryDetailWrong(count),
              MistakeKind.shortHold => null,
            };
    }

    return list([
      ?words(MistakeKind.missed),
      ?words(MistakeKind.wrong),
      ?words(MistakeKind.early),
      ?words(MistakeKind.late),
      if (redo.excess > 0) l10n.summaryDetailExtra(redo.excess),
    ]);
  }

  /// A note as it is said: "fa dièse" rather than its sign.
  String noteName(ReplayScore score, NoteJudgment j, {bool inside = false}) {
    final note = j.noteIndex >= 0 && j.noteIndex < score.notes.length
        ? score.notes[j.noteIndex]
        : TimedNote(pitch: j.pitch, startMs: j.startMs, durationMs: 0);
    final name = noteNameFor(
      pitch: note.pitch,
      diatonic: note.diatonic,
      keyFifths: score.keyAt(score.slotOf(j.startMs)),
    );
    final base = NoteName(
      name.degree,
      0,
    ).label(solfege: _naming.solfege, frenchRe: _naming.frenchRe);
    final said = name.alter == 0
        ? base
        : l10n.noteAltered(base, switch (name.alter) {
            1 => 'sharp',
            -1 => 'flat',
            2 => 'doubleSharp',
            _ => 'doubleFlat',
          });
    // Letters stay capital; "ré" is a word like another.
    return inside && _naming.solfege ? said.toLowerCase() : said;
  }

  /// The short name written on a key.
  String keyName(ReplayScore score, NoteJudgment j) {
    final note = j.noteIndex >= 0 && j.noteIndex < score.notes.length
        ? score.notes[j.noteIndex]
        : TimedNote(pitch: j.pitch, startMs: j.startMs, durationMs: 0);
    final label = noteLabel(
      note,
      solfege: _naming.solfege,
      frenchRe: _naming.frenchRe,
      keyFifths: score.keyAt(score.slotOf(j.startMs)),
    );
    return _naming.solfege ? label.toLowerCase() : label;
  }

  /// Grammatical form of the name of a kit piece, for the words around it.
  String kitForm(String pieceId) =>
      l10n.kitPieceForm(pieceId == kKickPieceId ? 'kitPieceKick' : pieceId);

  /// What happened, in a few words: "Ré manqué".
  String mistake(ReplayScore score, RunMistake m) {
    final kit = score.isPercussion;
    final subject = m.expected.isEmpty ? [?m.played] : m.expected;
    final pieceId = kit ? drumPieceIdOf(subject.first.pitch) : null;
    String nameOf(NoteJudgment j, {bool inside = false}) => kit
        ? kitPieceLabelOf(l10n, drumPieceIdOf(j.pitch))
        : noteName(score, j, inside: inside);
    final names = <String>{
      for (final (i, j) in subject.indexed) nameOf(j, inside: i > 0),
    }.toList();
    final name = list(names);
    final form = pieceId != null
        ? kitForm(pieceId)
        : (names.length > 1 ? 'many' : 'm');
    return switch (m.kind) {
      MistakeKind.missed => l10n.reviewMissed(name, form),
      MistakeKind.early => l10n.reviewEarly(name),
      MistakeKind.late when m.waitMode => l10n.reviewFound(
        name,
        decimal(m.reactionMs / 1000),
        form,
      ),
      MistakeKind.late => l10n.reviewLate(name),
      MistakeKind.shortHold => l10n.reviewShort(name, form),
      MistakeKind.wrong when m.expected.isEmpty => l10n.reviewExtra(name, form),
      MistakeKind.wrong => l10n.reviewInstead(
        nameOf(m.played!),
        nameOf(m.expected.first, inside: true),
      ),
    };
  }

  /// Where it happened: "Mesure 13, temps 2, main droite".
  String place(ReplayScore score, RunMistake m) {
    final (:beat, :half) = score.beatAt(m.startMs, m.slot);
    final at = half
        ? l10n.reviewBeatHalf(m.measure + 1, beat)
        : l10n.reviewBeat(m.measure + 1, beat);
    // A note played in excess belongs to no hand.
    final index = m.expected.isEmpty ? -1 : m.expected.first.noteIndex;
    if (score.isPercussion || index < 0 || index >= score.notes.length) {
      return at;
    }
    final hand = score.notes[index].staff >= 2 ? 'left' : 'right';
    return '$at, ${l10n.reviewHand(hand)}';
  }

  /// One decimal, with the separator of the language.
  String decimal(double value) {
    final text = value.toStringAsFixed(1);
    return l10n.localeName.startsWith('en') ? text : text.replaceAll('.', ',');
  }

  /// A length in beats: "un demi-temps".
  String beats(double beats) {
    if ((beats - .25).abs() < .08) return l10n.reviewBeats('quarter');
    if ((beats - .5).abs() < .12) return l10n.reviewBeats('half');
    if ((beats - 1).abs() < .05) return l10n.reviewBeats('one');
    return l10n.reviewBeats(decimal(beats));
  }
}
