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

/// Pieces of the online catalogue as the store captures show it (change:
/// restyle-music-app): real scores, with their facts and first notes as the
/// server sends them, so that no capture depends on a live one.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/state/score_catalog.dart';

/// How many piano scores the catalogue has. To refresh with the captures.
const int kCaptureCatalogueTotal = 1520;

const List<({CatalogHit hit, Map<String, String> titles})> _pieces = [
  (
    titles: {
      'en': 'Für Elise',
      'fr': 'La Lettre à Élise',
      'it': 'Per Elisa',
      'es': 'Para Elisa',
    },
    hit: CatalogHit(
      id: '01a2a826-62ff-76f2-abc7-cd76cefa0e21',
      composer: 'Ludwig van Beethoven',
      level: PracticeLevel.intermediate,
      license: 'CC0-1.0',
      source: 'pdmx',
      tempoBpm: 68,
      timeSig: '3/8',
      keyFifths: 0,
      minNoteValue: 32,
      lowestMidi: 33,
      highestMidi: 100,
      measureCount: 106,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 G2 0 3/8 E5/16 D#5/16 | E5/16 D#5/16 E5/16 B4/16 Dn5/16 C5/16 | A4/8 r/16 C4/16 E4/16 A4/16',
    ),
  ),
  (
    titles: {
      'en': 'Clair de lune',
      'fr': 'Clair de lune',
      'it': 'Clair de lune',
      'es': 'Claro de luna',
    },
    hit: CatalogHit(
      id: '019f709a-f3d4-7043-a609-1b64bf670ab0',
      composer: 'Claude Debussy',
      level: PracticeLevel.advanced,
      license: 'PublicDomain',
      source: 'musetrainer',
      tempoBpm: 80,
      timeSig: '9/8',
      keyFifths: -5,
      minNoteValue: 16,
      lowestMidi: 27,
      highestMidi: 97,
      measureCount: 72,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 G2 -5 9/8 A5/8 A5/4. F5/4. | F5/8 E5/8 F5/8 E5/2. | E5/8 D5/8 E5/8 D5/8~2:3 F5/8~2:3 F5/8~2:3 D5/8~2:3',
    ),
  ),
  (
    titles: {
      'en': 'Gymnopédie No. 1',
      'fr': 'Gymnopédie n° 1',
      'it': 'Gymnopédie n. 1',
      'es': 'Gymnopédie n.º 1',
    },
    hit: CatalogHit(
      id: '019f7098-be70-7eb3-b25f-173c9a6d0691',
      composer: 'Erik Satie',
      level: PracticeLevel.intermediate,
      license: 'PublicDomain',
      source: 'mutopia',
      tempoBpm: 72,
      timeSig: '3/4',
      keyFifths: 2,
      minNoteValue: 4,
      lowestMidi: 33,
      highestMidi: 81,
      measureCount: 47,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes: '1 G2 2 3/4 F4/2 | r/4 F4/2 | r/4 F4/2',
    ),
  ),
  (
    titles: {
      'en': 'Minuet in G',
      'fr': 'Menuet en sol',
      'it': 'Minuetto in sol',
      'es': 'Minueto en sol',
    },
    hit: CatalogHit(
      id: '01a2a826-90f6-75a3-b0e8-e16f0bbcf6f3',
      composer: 'Christian Petzold',
      level: PracticeLevel.beginner,
      license: 'CC0-1.0',
      source: 'pdmx',
      tempoBpm: 120,
      timeSig: '3/4',
      keyFifths: 1,
      minNoteValue: 32,
      lowestMidi: 43,
      highestMidi: 83,
      measureCount: 32,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4 | E5/4 C5/32 B4/32 C5/16 D5/8 E5/8 F5/8',
    ),
  ),
  (
    titles: {
      'en': 'Nocturne Op. 9 No. 2',
      'fr': 'Nocturne op. 9 n° 2',
      'it': 'Notturno op. 9 n. 2',
      'es': 'Nocturno op. 9 n.º 2',
    },
    hit: CatalogHit(
      id: '01a2a826-c03e-7922-98ff-460af4998f43',
      composer: 'Frédéric Chopin',
      level: PracticeLevel.intermediate,
      license: 'CC0-1.0',
      source: 'pdmx',
      tempoBpm: 56,
      timeSig: '12/8',
      keyFifths: -3,
      minNoteValue: 32,
      lowestMidi: 32,
      highestMidi: 99,
      measureCount: 36,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 G2 -3 12/8 B4/8 | G5/4. G5/8 F5/8 G5/8 F5/4. E5/4 B4/8 | G5/4 C5/8 C6/4 G5/8 B5/4. A5/4 G5/8',
    ),
  ),
  (
    titles: {
      'en': 'Arabesque No. 1',
      'fr': 'Arabesque n° 1',
      'it': 'Arabesque n. 1',
      'es': 'Arabesca n.º 1',
    },
    hit: CatalogHit(
      id: '01a2a826-2d15-7992-9fa3-2c1e0ac1c2dd',
      composer: 'Claude Debussy',
      level: PracticeLevel.intermediate,
      license: 'CC0-1.0',
      source: 'pdmx',
      tempoBpm: 130,
      timeSig: '4/4',
      keyFifths: 4,
      minNoteValue: 8,
      lowestMidi: 28,
      highestMidi: 92,
      measureCount: 107,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 G2 4 4/4 C5/8~3:2 E5/8~3:2 F5/8~3:2 G5/8~3:2 D5/8~3:2 B4/8~3:2 r/4 | r/4 A4/8~3:2 C5/8~3:2 D5/8~3:2 E5/8~3:2 B4/8~3:2 G4/8~3:2 r/4 | r/4 C5/4 F5/4 C5/4',
    ),
  ),
  (
    titles: {'en': 'Canon', 'fr': 'Canon', 'it': 'Canone', 'es': 'Canon'},
    hit: CatalogHit(
      id: '01a2a827-7bce-7861-ac17-9437a414d47e',
      composer: 'Johann Pachelbel',
      level: PracticeLevel.beginner,
      license: 'CC0-1.0',
      source: 'pdmx',
      tempoBpm: 66,
      timeSig: '4/4',
      keyFifths: 0,
      minNoteValue: 8,
      lowestMidi: 48,
      highestMidi: 74,
      measureCount: 65,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes: '1 G2 0 4/4 A4/1 | G4/1 | F4/1',
    ),
  ),
  (
    titles: {
      'en': 'Moonlight Sonata',
      'fr': 'Sonate au clair de lune',
      'it': 'Sonata al chiaro di luna',
      'es': 'Sonata claro de luna',
    },
    hit: CatalogHit(
      id: '01a2a826-47de-73f3-9392-8718758a8a6c',
      composer: 'Ludwig van Beethoven',
      level: PracticeLevel.intermediate,
      license: 'CC0-1.0',
      source: 'pdmx',
      tempoBpm: 45,
      timeSig: '4/4',
      keyFifths: 4,
      minNoteValue: 16,
      lowestMidi: 29,
      highestMidi: 87,
      measureCount: 69,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 G2 4 4/4 G3/8~3:2 C4/8~3:2 E4/8~3:2 G3/8~3:2 C4/8~3:2 E4/8~3:2 G3/8~3:2 C4/8~3:2 E4/8~3:2 G3/8~3:2 C4/8~3:2 E4/8~3:2 | G3/8~3:2 C4/8~3:2 E4/8~3:2 G3/8~3:2 C4/8~3:2 E4/8~3:2 G3/8~3:2 C4/8~3:2 E4/8~3:2 G3/8~3:2 C4/8~3:2 E4/8~3:2',
    ),
  ),
  (
    titles: {
      'en': 'Swan Lake',
      'fr': 'Le Lac des cygnes',
      'it': 'Il lago dei cigni',
      'es': 'El lago de los cisnes',
    },
    hit: CatalogHit(
      id: '019f709a-f5ac-7970-9e03-66c71df0e976',
      composer: 'Pyotr Ilyich Tchaikovsky',
      level: PracticeLevel.intermediate,
      license: 'PublicDomain',
      source: 'musetrainer',
      tempoBpm: 100,
      timeSig: '4/4',
      keyFifths: 2,
      minNoteValue: 8,
      lowestMidi: 48,
      highestMidi: 85,
      measureCount: 32,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 F4 2 4/4 B3/8 D4/8 F4/8 D4/8 B3/8 D4/8 F4/8 D4/8 | B3/8 D4/8 F4/8 D4/8 B3/8 D4/8 F4/8 D4/8 | B3/8 D4/8 F4/8 D4/8 B3/8 E4/8 G4/8 E4/8',
    ),
  ),
  (
    titles: {
      'en': 'Maple Leaf Rag',
      'fr': 'Maple Leaf Rag',
      'it': 'Maple Leaf Rag',
      'es': 'Maple Leaf Rag',
    },
    hit: CatalogHit(
      id: '019f709a-f4be-7800-9da9-e1edbde5f2f7',
      composer: 'Scott Joplin',
      level: PracticeLevel.advanced,
      license: 'PublicDomain',
      source: 'musetrainer',
      tempoBpm: 100,
      timeSig: '2/4',
      keyFifths: -4,
      minNoteValue: 16,
      lowestMidi: 32,
      highestMidi: 92,
      measureCount: 85,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 F4 -4 2/4 E3/8 | A3/8 C4/8 C4/8 An3/8 | B3/8 D4/8 D4/8 E3/8',
    ),
  ),
  (
    titles: {
      'en': 'Minuet K. 15c',
      'fr': 'Menuet K. 15c',
      'it': 'Minuetto K. 15c',
      'es': 'Minueto K. 15c',
    },
    hit: CatalogHit(
      id: '01a2a826-9556-7643-9621-bb799b2f1bdb',
      composer: 'Wolfgang Amadeus Mozart',
      level: PracticeLevel.beginner,
      license: 'CC0-1.0',
      source: 'pdmx',
      tempoBpm: 106,
      timeSig: '3/4',
      keyFifths: 1,
      minNoteValue: 16,
      lowestMidi: 38,
      highestMidi: 83,
      measureCount: 20,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 G2 1 3/4 G4/8 B4/8 D5/8 G5/8 F5/8 G5/8 | E5/8 G5/8 D5/8 G5/8 C5/8 G5/8 | B4/8 B5/8 A5/8 G5/8 F5/8 G5/8',
    ),
  ),
  (
    titles: {
      'en': 'Sonata facile, 2nd movement',
      'fr': 'Sonate facile, 2e mouvement',
      'it': 'Sonata facile, 2º movimento',
      'es': 'Sonata fácil, 2.º movimiento',
    },
    hit: CatalogHit(
      id: '01a2a826-f629-7330-9e34-b00a22ee0f09',
      composer: 'Wolfgang Amadeus Mozart',
      level: PracticeLevel.intermediate,
      license: 'CC-BY-SA-3.0',
      source: 'mutopia',
      tempoBpm: 60,
      timeSig: '3/4',
      keyFifths: 1,
      minNoteValue: 32,
      lowestMidi: 43,
      highestMidi: 87,
      measureCount: 74,
      hasPreview: true,
      instrument: ScoreInstrument.keyboard,
      openingNotes:
          '1 G2 1 3/4 B4/2 D5/16 C5/16 B4/16 C5/16 | D5/8. B4/16 G4/4 r/4 | G5/4. A5/16 G5/16 F5/16 E5/16 D5/16 C#5/16',
    ),
  ),
];

/// The pieces, named in [locale].
List<CatalogHit> captureCatalogue(String locale) => [
  for (final (:hit, :titles) in _pieces)
    CatalogHit(
      id: hit.id,
      title: titles[locale],
      composer: hit.composer,
      level: hit.level,
      license: hit.license,
      source: hit.source,
      tempoBpm: hit.tempoBpm,
      timeSig: hit.timeSig,
      keyFifths: hit.keyFifths,
      minNoteValue: hit.minNoteValue,
      lowestMidi: hit.lowestMidi,
      highestMidi: hit.highestMidi,
      measureCount: hit.measureCount,
      hasPreview: hit.hasPreview,
      instrument: hit.instrument,
      openingNotes: hit.openingNotes,
    ),
];

/// Answers every search with [pieces]. The rest is never asked for.
class CaptureCatalogue extends Fake implements CatalogService {
  CaptureCatalogue(this.pieces);

  final List<CatalogHit> pieces;

  @override
  Future<CatalogSearchPage> search({
    String query = '',
    String? author,
    PracticeLevel? level,
    CatalogFilters filters = const CatalogFilters(),
    int limit = 20,
    int offset = 0,
  }) async => CatalogSearchPage(
    hits: pieces.skip(offset).toList(),
    nextOffset: pieces.length,
    total: kCaptureCatalogueTotal,
  );

  @override
  Future<List<CatalogHit>> listSaved() async => const [];

  @override
  Future<CatalogAccessState?> dailyAccess() async => null;
}
