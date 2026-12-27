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

import '../l10n/gen/app_localizations.dart';
import '../state/note_ornament.dart';

/// What is said of an ornament, with its real notes. In [text] the notes to play
/// stand between two stars.
typedef OrnamentCopy = ({
  String name,
  String text,
  String listen,

  /// The keys shown, for a screen reader.
  String keys,
});

/// The name of [note] in a sentence, with the sharp of the text fonts: they have
/// no ♯.
String ornamentNoteName(
  OrnamentNote note, {
  required bool solfege,
  required bool frenchRe,
}) =>
    note.name.label(solfege: solfege, frenchRe: frenchRe).replaceAll('♯', '#');

OrnamentCopy ornamentCopy(
  AppLocalizations l10n,
  NoteOrnament ornament, {
  required bool solfege,
  required bool frenchRe,
}) {
  String name(OrnamentNote note) =>
      ornamentNoteName(note, solfege: solfege, frenchRe: frenchRe);
  final written = name(ornament.note);
  final played = ornament.played.map(name).toList();
  final (:title, :listen) = switch (ornament.kind) {
    OrnamentKind.trill => (
      title: l10n.ornamentTrillName,
      listen: l10n.ornamentListenTrill,
    ),
    OrnamentKind.mordent => (
      title: l10n.ornamentMordentName,
      listen: l10n.ornamentListenMordent,
    ),
    OrnamentKind.lowerMordent => (
      title: l10n.ornamentLowerMordentName,
      listen: l10n.ornamentListenMordent,
    ),
    OrnamentKind.turn => (
      title: l10n.ornamentTurnName,
      listen: l10n.ornamentListenTurn,
    ),
  };
  return (
    name: title,
    text: ornament.kind == OrnamentKind.trill
        ? l10n.ornamentAlternate('*$written*', '*${played.last}*')
        : l10n.ornamentThenHold('*${played.join(', ')}*', written),
    listen: listen,
    keys: l10n.ornamentKeys(switch ({written, ...played}.toList()) {
      [final a, final b, final c] => l10n.ornamentThreeNotes(a, b, c),
      [final a, final b] => l10n.ornamentTwoNotes(a, b),
      final notes => notes.join(', '),
    }),
  );
}
