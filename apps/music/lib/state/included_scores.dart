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

import 'catalog_names.dart';
import 'score_catalog.dart';

/// The pieces shipped in the app, five for each instrument, the easiest first
/// (change: include-catalogue-scores-in-music). Each one is the copy of a score of
/// the catalogue and has its id: it is one piece, with or without a network.
///
/// `assets/scores/included.json` records where each file comes from, its licence
/// and its checksum; a test compares the two.
const List<CatalogEntry> includedScores = [
  CatalogEntry(
    id: 'catalog-01a2ccfe-14b5-76a1-a2f2-3642cd916fce',
    catalogId: '01a2ccfe-14b5-76a1-a2f2-3642cd916fce',
    title: 'Ah ! vous dirai-je, maman',
    composer: 'Traditional',
    arranger: 'Cymbra',
    assetPath: 'assets/scores/included/ah_vous_dirai_je_maman.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'en': LocalizedName(title: 'Twinkle, Twinkle, Little Star'),
      'fr': LocalizedName(
        title: 'Ah ! vous dirai-je, maman',
        composer: 'Traditionnel',
      ),
      'es': LocalizedName(
        title: 'Estrellita, ¿dónde estás?',
        composer: 'Tradicional',
      ),
      'it': LocalizedName(
        title: 'Brilla, brilla la stellina',
        composer: 'Tradizionale',
      ),
    },
    timeSig: '4/4',
    tempoBpm: 92,
    measureCount: 12,
    openingNotes:
        '1 G2 0 4/4 C4/4 C4/4 G4/4 G4/4 | '
        'A4/4 A4/4 G4/2 | '
        'F4/4 F4/4 E4/4 E4/4',
  ),
  CatalogEntry(
    id: 'catalog-01a2a827-6782-71a3-8fa4-37b4e780d276',
    catalogId: '01a2a827-6782-71a3-8fa4-37b4e780d276',
    title: 'Ode to Joy',
    composer: 'Ludwig van Beethoven',
    arranger: 'Daniele Sartor',
    assetPath: 'assets/scores/included/ode_to_joy.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'en': LocalizedName(title: 'Ode to Joy'),
      'fr': LocalizedName(title: 'Hymne à la joie'),
      'es': LocalizedName(title: 'Himno a la alegría'),
      'it': LocalizedName(title: 'Inno alla gioia'),
    },
    timeSig: '4/4',
    tempoBpm: 116,
    measureCount: 28,
    openingNotes:
        '1 G2 0 4/4 E4/4 E4/4 F4/4 G4/4 | '
        'G4/4 F4/4 E4/4 D4/4 | '
        'C4/4 C4/4 D4/4 E4/4',
  ),
  CatalogEntry(
    id: 'catalog-01a2a826-90f6-75a3-b0e8-e16f0bbcf6f3',
    catalogId: '01a2a826-90f6-75a3-b0e8-e16f0bbcf6f3',
    title: 'Minuet in G major, BWV Anh. 114',
    composer: 'Christian Petzold',
    assetPath: 'assets/scores/included/minuet_in_g.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'en': LocalizedName(title: 'Minuet in G'),
      'fr': LocalizedName(title: 'Menuet en sol'),
      'es': LocalizedName(title: 'Minueto en sol'),
      'it': LocalizedName(title: 'Minuetto in sol'),
    },
    timeSig: '3/4',
    tempoBpm: 120,
    measureCount: 32,
    openingNotes:
        '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | '
        'D5/4 G4/4 G4/4 | '
        'E5/4 C5/32 B4/32 C5/16 D5/8 E5/8 F5/8',
  ),
  CatalogEntry(
    id: 'catalog-019f7098-be70-7eb3-b25f-173c9a6d0691',
    catalogId: '019f7098-be70-7eb3-b25f-173c9a6d0691',
    title: 'Gymnopédie No. 1',
    composer: 'Erik Satie',
    assetPath: 'assets/scores/included/gymnopedie_no_1.musicxml',
    level: PracticeLevel.intermediate,
    localizedNames: {
      'en': LocalizedName(title: 'Gymnopédie No. 1'),
      'fr': LocalizedName(title: 'Gymnopédie n° 1'),
      'es': LocalizedName(title: 'Gymnopédie n.º 1'),
      'it': LocalizedName(title: 'Gymnopédie n. 1'),
    },
    timeSig: '3/4',
    tempoBpm: 72,
    measureCount: 47,
    openingNotes:
        '1 G2 2 3/4 F4/2 | '
        'r/4 F4/2 | '
        'r/4 F4/2',
  ),
  CatalogEntry(
    id: 'catalog-01a2a826-62ff-76f2-abc7-cd76cefa0e21',
    catalogId: '01a2a826-62ff-76f2-abc7-cd76cefa0e21',
    title: 'Fur Elise',
    composer: 'Ludwig van Beethoven',
    assetPath: 'assets/scores/included/fur_elise.musicxml',
    level: PracticeLevel.intermediate,
    localizedNames: {
      'en': LocalizedName(title: 'Für Elise'),
      'fr': LocalizedName(title: 'La Lettre à Élise'),
      'es': LocalizedName(title: 'Para Elisa'),
      'it': LocalizedName(title: 'Per Elisa'),
    },
    timeSig: '3/8',
    tempoBpm: 68,
    measureCount: 106,
    openingNotes:
        '1 G2 0 3/8 E5/16 D#5/16 | '
        'E5/16 D#5/16 E5/16 B4/16 Dn5/16 C5/16 | '
        'A4/8 r/16 C4/16 E4/16 A4/16',
  ),
  CatalogEntry(
    id: 'catalog-01a2ccfe-153b-7461-975c-8a0ac40a747f',
    catalogId: '01a2ccfe-153b-7461-975c-8a0ac40a747f',
    title: 'Premiers pas',
    composer: 'Cymbra',
    assetPath: 'assets/scores/included/premiers_pas_batterie.musicxml',
    level: PracticeLevel.beginner,
    instrument: ScoreInstrument.percussion,
    localizedNames: {
      'en': LocalizedName(title: 'First Steps'),
      'fr': LocalizedName(title: 'Premiers pas'),
      'es': LocalizedName(title: 'Primeros pasos'),
      'it': LocalizedName(title: 'Primi passi'),
    },
    timeSig: '4/4',
    tempoBpm: 72,
    measureCount: 8,
    openingNotes:
        '1 P 0 4/4 G5x/4 C5+G5x/4 G5x/4 C5+G5x/4 & '
        'F4/4 r/4 F4/4 r/4',
  ),
  CatalogEntry(
    id: 'catalog-01a2ccfe-1540-77c1-b1bd-c03f2c72a4e6',
    catalogId: '01a2ccfe-1540-77c1-b1bd-c03f2c72a4e6',
    title: 'Rock basique',
    composer: 'Cymbra',
    assetPath: 'assets/scores/included/rock_basique.musicxml',
    level: PracticeLevel.beginner,
    instrument: ScoreInstrument.percussion,
    localizedNames: {
      'en': LocalizedName(title: 'Basic Rock'),
      'fr': LocalizedName(title: 'Rock basique'),
      'es': LocalizedName(title: 'Rock básico'),
      'it': LocalizedName(title: 'Rock di base'),
    },
    timeSig: '4/4',
    tempoBpm: 92,
    measureCount: 8,
    openingNotes:
        '1 P 0 4/4 G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5x/8 & '
        'F4/4 r/4 F4/4 r/4',
  ),
  CatalogEntry(
    id: 'catalog-01a2ccfe-1515-7250-a952-a273610903b9',
    catalogId: '01a2ccfe-1515-7250-a952-a273610903b9',
    title: 'Groove ouvert',
    composer: 'Cymbra',
    assetPath: 'assets/scores/included/groove_ouvert.musicxml',
    level: PracticeLevel.intermediate,
    instrument: ScoreInstrument.percussion,
    localizedNames: {
      'en': LocalizedName(title: 'Open Groove'),
      'fr': LocalizedName(title: 'Groove ouvert'),
      'es': LocalizedName(title: 'Groove abierto'),
      'it': LocalizedName(title: 'Groove aperto'),
    },
    timeSig: '4/4',
    tempoBpm: 100,
    measureCount: 8,
    openingNotes:
        '1 P 0 4/4 G5x+A5x/4 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5o/8 & '
        'F4/8 r/8 r/4 F4/8 F4/8 r/4',
  ),
  CatalogEntry(
    id: 'catalog-01a2ccfe-14c9-7ed1-b823-d5b6a6b55097',
    catalogId: '01a2ccfe-14c9-7ed1-b823-d5b6a6b55097',
    title: 'Douze mesures de blues',
    composer: 'Cymbra',
    assetPath: 'assets/scores/included/douze_mesures_de_blues.musicxml',
    level: PracticeLevel.intermediate,
    instrument: ScoreInstrument.percussion,
    localizedNames: {
      'en': LocalizedName(title: 'Twelve-Bar Blues'),
      'fr': LocalizedName(title: 'Douze mesures de blues'),
      'es': LocalizedName(title: 'Blues de doce compases'),
      'it': LocalizedName(title: 'Blues in dodici battute'),
    },
    timeSig: '12/8',
    tempoBpm: 144,
    measureCount: 12,
    openingNotes:
        '1 P 0 12/8 A5x/4 G5x/8 C5+G5x/4 G5x/8 G5x/4 G5x/8 C5+G5x/4 G5x/8 & '
        'F4/4. r/4. F4/4. r/4.',
  ),
  CatalogEntry(
    id: 'catalog-01a2ccfe-14bf-7652-a6ce-ec5356393726',
    catalogId: '01a2ccfe-14bf-7652-a6ce-ec5356393726',
    title: 'Autour des fûts',
    composer: 'Cymbra',
    assetPath: 'assets/scores/included/autour_des_futs.musicxml',
    level: PracticeLevel.advanced,
    instrument: ScoreInstrument.percussion,
    localizedNames: {
      'en': LocalizedName(title: 'Around the Drums'),
      'fr': LocalizedName(title: 'Autour des fûts'),
      'es': LocalizedName(title: 'Alrededor de los tambores'),
      'it': LocalizedName(title: 'Intorno ai tamburi'),
    },
    timeSig: '4/4',
    tempoBpm: 112,
    measureCount: 8,
    openingNotes:
        '1 P 0 4/4 G5x+A5x/4 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5x/8 & '
        'F4/8 F4/8 r/4 F4/8 F4/8 r/4',
  ),
];

/// The pieces shipped only for the lessons, which the credits name too. Their
/// first notes are written here because the server, which computes them for the
/// catalogue, never sees these files.
const List<CatalogEntry> lessonOnlyPieces = [
  CatalogEntry(
    id: 'au-clair-de-la-lune',
    title: 'Au clair de la lune',
    composer: 'Traditional',
    arranger: 'Cymbra',
    assetPath: 'assets/scores/beginner/au_clair_de_la_lune.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'en': LocalizedName(title: 'Au clair de la lune'),
      'fr': LocalizedName(
        title: 'Au clair de la lune',
        composer: 'Traditionnel',
      ),
      'es': LocalizedName(
        title: 'Au clair de la lune',
        composer: 'Tradicional',
      ),
      'it': LocalizedName(
        title: 'Au clair de la lune',
        composer: 'Tradizionale',
      ),
    },
    openingNotes:
        '1 G2 0 4/4 C4/4 C4/4 C4/4 D4/4 | '
        'E4/2 D4/2 | '
        'C4/4 E4/4 D4/4 D4/4 | '
        'C4/1',
  ),
  CatalogEntry(
    id: 'mary-had-a-little-lamb',
    title: 'Mary Had a Little Lamb',
    composer: 'Traditional',
    arranger: 'Cymbra',
    assetPath: 'assets/scores/beginner/mary_had_a_little_lamb.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'en': LocalizedName(title: 'Mary Had a Little Lamb'),
      'fr': LocalizedName(
        title: 'Mary Had a Little Lamb',
        composer: 'Traditionnel',
      ),
      'es': LocalizedName(
        title: 'Mary Had a Little Lamb',
        composer: 'Tradicional',
      ),
      'it': LocalizedName(
        title: 'Mary Had a Little Lamb',
        composer: 'Tradizionale',
      ),
    },
    openingNotes:
        '1 G2 0 4/4 E4/4 D4/4 C4/4 D4/4 | '
        'E4/4 E4/4 E4/2 | '
        'D4/4 D4/4 D4/4 r/4 | '
        'E4/4 G4/4 G4/4 r/4',
  ),
  CatalogEntry(
    id: 'twinkle-simple',
    title: 'Twinkle, Twinkle (simple)',
    composer: 'Traditional',
    arranger: 'Cymbra',
    assetPath: 'assets/scores/beginner/twinkle_simple.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'en': LocalizedName(title: 'Twinkle, Twinkle, Little Star'),
      'fr': LocalizedName(
        title: 'Ah ! vous dirai-je, maman',
        composer: 'Traditionnel',
      ),
      'es': LocalizedName(
        title: 'Estrellita, ¿dónde estás?',
        composer: 'Tradicional',
      ),
      'it': LocalizedName(
        title: 'Brilla, brilla la stellina',
        composer: 'Tradizionale',
      ),
    },
    openingNotes:
        '1 G2 0 4/4 C4/4 C4/4 G4/4 G4/4 | '
        'A4/4 A4/4 G4/2 | '
        'F4/4 F4/4 E4/4 E4/4 | '
        'D4/4 D4/4 C4/2',
  ),
  CatalogEntry(
    id: 'frere-jacques',
    title: 'Frère Jacques',
    composer: 'Traditional',
    arranger: 'Cymbra',
    assetPath: 'assets/scores/beginner/frere_jacques.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'en': LocalizedName(title: 'Frère Jacques'),
      'fr': LocalizedName(title: 'Frère Jacques', composer: 'Traditionnel'),
      'es': LocalizedName(title: 'Frère Jacques', composer: 'Tradicional'),
      'it': LocalizedName(title: 'Frère Jacques', composer: 'Tradizionale'),
    },
    openingNotes:
        '1 G2 0 4/4 C4/4 D4/4 E4/4 C4/4 | '
        'C4/4 D4/4 E4/4 C4/4 | '
        'E4/4 F4/4 G4/2 | '
        'E4/4 F4/4 G4/2',
  ),
  CatalogEntry(
    id: 'ode-to-joy',
    title: 'Ode to Joy (theme)',
    composer: 'Ludwig van Beethoven',
    arranger: 'Cymbra',
    assetPath: 'assets/scores/beginner/ode_to_joy.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'fr': LocalizedName(title: 'Hymne à la joie'),
      'es': LocalizedName(title: 'Himno a la alegría'),
      'it': LocalizedName(title: 'Inno alla gioia'),
    },
    openingNotes:
        '1 G2 0 4/4 E4/4 E4/4 F4/4 G4/4 | '
        'G4/4 F4/4 E4/4 D4/4 | '
        'C4/4 C4/4 D4/4 E4/4',
  ),
  CatalogEntry(
    id: 'minuet-in-g',
    title: 'Minuet in G (BWV Anh. 114)',
    composer: 'Christian Petzold',
    arranger: 'Cymbra',
    assetPath: 'assets/scores/intermediate/minuet_in_g.musicxml',
    level: PracticeLevel.intermediate,
    localizedNames: {
      'fr': LocalizedName(title: 'Menuet en sol'),
      'es': LocalizedName(title: 'Minueto en sol'),
      'it': LocalizedName(title: 'Minuetto in sol'),
    },
    openingNotes:
        '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | '
        'D5/4 G4/4 G4/4 | '
        'E5/4 C5/8 D5/8 E5/8 F5/8',
  ),
];
