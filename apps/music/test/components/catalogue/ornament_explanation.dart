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

import 'package:flutter/material.dart';
import 'package:music/components/ornament_explanation.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/notation/ornament_copy.dart';
import 'package:music/state/note_ornament.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

const _d = OrnamentNote(pitch: 74, diatonic: 36);
const _e = OrnamentNote(pitch: 76, diatonic: 37);
const _fSharp = OrnamentNote(pitch: 78, diatonic: 38);
const _g = OrnamentNote(pitch: 79, diatonic: 39);

const _trill = NoteOrnament(kind: OrnamentKind.trill, note: _fSharp, above: _g);
const _mordent = NoteOrnament(
  kind: OrnamentKind.mordent,
  note: _e,
  above: _fSharp,
);
const _lowerMordent = NoteOrnament(
  kind: OrnamentKind.lowerMordent,
  note: _e,
  below: _d,
  leftHand: true,
);
const _turn = NoteOrnament(
  kind: OrnamentKind.turn,
  note: _e,
  above: _fSharp,
  below: _d,
);

final ornamentExplanationSamples = CatalogueEntry('ornament_explanation', (
  context,
) {
  final l10n = AppLocalizations.of(context);
  OrnamentCopy copy(NoteOrnament ornament) =>
      ornamentCopy(l10n, ornament, solfege: true, frenchRe: true);
  String name(OrnamentNote note) =>
      ornamentNoteName(note, solfege: true, frenchRe: true);
  final words = (
    easier: l10n.ornamentEasier,
    understood: l10n.ornamentUnderstood,
    allSigns: l10n.ornamentAllSigns,
    close: l10n.notationHelpClose,
  );
  OrnamentWindow window(List<NoteOrnament> ornaments) => OrnamentWindow(
    title: l10n.ornamentNewSigns(ornaments.length),
    ornaments: ornaments,
    copyOf: copy,
    nameOf: name,
    words: words,
    onListen: (_) {},
    onUnderstood: nothing,
  );
  return [
    CatalogueSection('OrnamentWindow', [
      window(const [_trill, _mordent]),
      window(const [_trill]),
      window(const [_lowerMordent, _turn]),
    ]),
    CatalogueSection('OrnamentBubble', [
      SizedBox(
        width: OrnamentBubble.widthOf(context),
        child: OrnamentBubble(
          ornament: _trill,
          copy: copy(_trill),
          nameOf: name,
          words: words,
          onListen: nothing,
          onAllSigns: nothing,
          onClose: nothing,
        ),
      ),
      CustomPaint(
        size: Size(context.metrics.compact ? 60 : 110, 80),
        painter: OrnamentMarkPainter(
          sign: const Offset(40, 40),
          radius: context.metrics.compact ? 19 : 32,
          ring: context.tokens.accent,
          bubble: context.tokens.surface,
          arrowX: context.metrics.compact ? 71 : 106,
          side: OrnamentBubbleSide.right,
        ),
      ),
    ]),
  ];
});
