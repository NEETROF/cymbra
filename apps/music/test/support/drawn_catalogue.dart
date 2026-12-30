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
import 'package:music/services/catalog_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/score_catalog.dart';

import 'long_titles.dart';

CatalogHit _hit(
  String title,
  String composer,
  PracticeLevel level,
  int bpm,
  String time,
  String? notes, {
  int fifths = 0,
  bool preview = true,
  bool drums = false,
  int lowest = 33,
  int highest = 100,
}) => CatalogHit(
  id: title,
  title: title,
  composer: composer,
  level: level,
  license: 'CC-BY-4.0',
  source: 'mutopia',
  tempoBpm: bpm,
  timeSig: time,
  keyFifths: fifths,
  minNoteValue: 16,
  lowestMidi: lowest,
  highestMidi: highest,
  hasPreview: preview,
  instrument: drums ? ScoreInstrument.percussion : ScoreInstrument.keyboard,
  openingNotes: notes,
);

const _easy = PracticeLevel.beginner;
const _medium = PracticeLevel.intermediate;
const _hard = PracticeLevel.advanced;

/// The nine pieces of the drawn catalogue (`CAT` of `design/music/generator`).
final drawnPieces = [
  _hit(
    'Lettre à Élise',
    'Ludwig van Beethoven',
    _medium,
    72,
    '3/8',
    '1 G2 0 3/8 E5/16 D#5/16 | E5/16 D#5/16 E5/16 B4/16 Dn5/16 C5/16 | A4/8',
  ),
  _hit(
    'Gymnopédie n° 1',
    'Erik Satie',
    _medium,
    66,
    '3/4',
    '1 G2 2 3/4 r/4 F5/4 A5/4 | G5/4 F5/4 C5/4 | B4/4 C5/4 D5/4',
    fifths: 2,
  ),
  _hit(
    'Frère Jacques',
    'Traditionnel',
    _easy,
    100,
    '4/4',
    '1 G2 0 4/4 C4/4 D4/4 E4/4 C4/4 | C4/4 D4/4 E4/4 C4/4',
    preview: false,
  ),
  _hit(
    'Prélude en mi mineur',
    'Frédéric Chopin',
    _hard,
    60,
    '4/4',
    '1 G2 1 4/4 B4/2. C5/4 | B4/2. C5/4 | B4/2. C5/4',
    fifths: 1,
  ),
  _hit(
    'Sonatine op. 36 n° 1',
    'Muzio Clementi',
    _medium,
    150,
    '4/4',
    '1 G2 0 4/4 C5/4 E5/8 C5/8 G4/4 G4/4 | C5/4 E5/8 C5/8 G5/2',
  ),
  _hit(
    'Jésus que ma joie demeure',
    'Johann Sebastian Bach',
    _medium,
    100,
    '9/8',
    '1 G2 1 9/8 r/8 G4/8 A4/8 B4/8 D5/8 C5/8 C5/8 E5/8 D5/8 | D5/8 G5/8 F5/8',
    fifths: 1,
    preview: false,
  ),
  _hit(
    'Menuet en sol',
    'Christian Petzold',
    _medium,
    100,
    '3/4',
    '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4 | '
        'E5/4 C5/8 D5/8 E5/8 F5/8',
    fifths: 1,
  ),
  _hit(
    'Prélude en do majeur',
    'Johann Sebastian Bach',
    _medium,
    66,
    '4/4',
    '1 G2 0 4/4 r/8 G4/16 C5/16 E5/16 G4/16 C5/16 E5/16 '
        'r/8 G4/16 C5/16 E5/16 G4/16 C5/16 E5/16',
  ),
  _hit(
    'Arabesque n° 1',
    'Claude Debussy',
    _medium,
    100,
    '4/4',
    '1 G2 4 4/4 r/4 C5/8 E5/8 F5/8 E5/8 C5/8 B4/8 | r/4',
    fifths: 4,
  ),
];

CatalogHit _beat(String title, PracticeLevel level, int bpm, String notes) =>
    _hit(title, 'Cymbra', level, bpm, '4/4', '1 P 0 4/4 $notes', drums: true);

/// The nine drum pieces of the drawn catalogue (`DCAT`).
final drawnBeats = [
  _beat(
    'Rock syncopé',
    _medium,
    100,
    'G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5x/8 & '
        'F4/4 r/8 F4/8 r/8 F4/8 r/4',
  ),
  _beat(
    'Disco',
    _medium,
    150,
    'G5x/8 G5o/8 C5+G5x/8 G5o/8 G5x/8 G5o/8 C5+G5x/8 G5o/8 & '
        'F4/4 F4/4 F4/4 F4/4',
  ),
  _beat(
    'Premiers pas',
    _easy,
    66,
    'G5x/4 C5+G5x/4 G5x/4 C5+G5x/4 & F4/4 r/4 F4/4 r/4',
  ),
  _beat(
    'Rock basique',
    _easy,
    100,
    'G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5x/8 & '
        'F4/4 r/4 F4/4 r/4',
  ),
  _beat(
    'Groove ouvert',
    _medium,
    100,
    'G5x+A5x/4 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5o/8 & '
        'F4/8 r/8 r/4 F4/8 F4/8 r/4',
  ),
  _beat(
    'Autour des fûts',
    _hard,
    100,
    'G5x+A5x/4 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5x/8 & '
        'F4/8 F4/8 r/4 F4/8 F4/8 r/4',
  ),
  _beat(
    'Pop à la noire',
    _easy,
    66,
    'A5x/4 C5+G5x/4 G5x/4 C5+G5x/4 & F4/8 F4/8 r/4 F4/4 r/4',
  ),
  _beat(
    'Demi-tempo',
    _medium,
    66,
    'G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 & '
        'F4/4 r/8 F4/8 r/4 r/4',
  ),
  _beat('Marche', _easy, 100, 'C5/4 C5/4 C5/4 C5/4 & F4/4 r/4 F4/4 r/4'),
];

/// The same piece as the server gives it when it knows no first notes.
CatalogHit withoutNotes(CatalogHit h) => _like(h);

/// The same piece under its long title.
CatalogHit longTitled(CatalogHit h) =>
    _like(h, title: longTitles[h.title], notes: h.openingNotes);

CatalogHit _like(CatalogHit h, {String? title, String? notes}) => CatalogHit(
  id: h.id,
  title: title ?? h.title,
  composer: h.composer,
  level: h.level,
  license: h.license,
  source: h.source,
  tempoBpm: h.tempoBpm,
  timeSig: h.timeSig,
  keyFifths: h.keyFifths,
  minNoteValue: h.minNoteValue,
  lowestMidi: h.lowestMidi,
  highestMidi: h.highestMidi,
  hasPreview: h.hasPreview,
  instrument: h.instrument,
  openingNotes: notes,
);

ContributedScore _own(
  String title,
  PracticeLevel level,
  String time,
  String notes, {
  int fifths = 0,
  String? status,
  RightsBasis basis = RightsBasis.publicDomain,
  bool favorite = false,
  List<String> collections = const [],
}) => ContributedScore(
  id: title,
  title: title,
  level: level,
  createdAt: DateTime.utc(2026, 5),
  measureCount: 16,
  timeSig: time,
  keyFifths: fifths,
  proposalStatus: status,
  rightsBasis: basis.wire,
  favorite: favorite,
  openingNotes: '1 G2 $fifths $time $notes',
  collectionIds: collections,
);

/// The four scores the player added, in the drawings.
List<ContributedScore> drawnOwn({
  bool favorite = false,
  List<String> collections = const [],
}) => [
  _own(
    'Valse du dimanche',
    _easy,
    '3/4',
    'G4/4 B4/4 D5/4 | C5/4 A4/4 F4/4',
    favorite: favorite,
    collections: collections,
  ),
  _own(
    'Petit matin',
    _easy,
    '4/4',
    'E4/4 G4/4 A4/4 G4/4 | E4/4 D4/4 C4/2',
    basis: RightsBasis.privateUse,
  ),
  _own(
    'Ritournelle',
    _medium,
    '2/4',
    'E5/8 D5/8 C5/8 D5/8 | E5/4 G4/4',
    status: 'pending',
  ),
  _own(
    'Chanson d’hiver',
    _medium,
    '3/4',
    'D5/4 B4/4 G4/4 | A4/4 B4/4 G4/4',
    fifths: 1,
    status: 'rejected',
  ),
];
