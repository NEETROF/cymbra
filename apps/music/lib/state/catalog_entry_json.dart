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

/// What the device keeps of a score to list it later without the network. Never
/// the notes of the score.
Map<String, dynamic> catalogEntryToJson(CatalogEntry e) => {
  'id': e.id,
  'title': e.title,
  'composer': e.composer,
  // Every language, so the list follows a language change offline too (change:
  // localize-music-catalog-names).
  if (e.localizedNames.isNotEmpty)
    'names': {
      for (final MapEntry(key: lang, value: n) in e.localizedNames.entries)
        lang: {
          if (n.title != null) 'title': n.title,
          if (n.composer != null) 'composer': n.composer,
        },
    },
  'level': e.level.name,
  if (e.catalogId != null) 'catalogId': e.catalogId,
  if (e.contributedId != null) 'contributedId': e.contributedId,
  if (e.uploaderHandle != null) 'uploaderHandle': e.uploaderHandle,
  if (e.assetPath.isNotEmpty) 'assetPath': e.assetPath,
  // What the card draws, so it is the same offline (change:
  // add-music-opening-notes).
  if (e.openingNotes != null) 'openingNotes': e.openingNotes,
  if (e.timeSig != null) 'timeSig': e.timeSig,
  if (e.tempoBpm != null) 'tempoBpm': e.tempoBpm,
  if (e.measureCount != null) 'measureCount': e.measureCount,
  if (e.instrument != null) 'instrument': e.instrument!.name,
};

/// Reads what [catalogEntryToJson] wrote, and the older files that lack a field.
CatalogEntry catalogEntryFromJson(Map<String, dynamic> j) => CatalogEntry(
  id: j['id'] as String,
  title: (j['title'] as String?) ?? '',
  composer: (j['composer'] as String?) ?? '',
  // Absent from the files written before names were translated.
  localizedNames: {
    if (j['names'] case final Map<String, dynamic> names)
      for (final MapEntry(key: lang, value: n) in names.entries)
        if (n is Map<String, dynamic>)
          lang: LocalizedName(
            title: n['title'] as String?,
            composer: n['composer'] as String?,
          ),
  },
  level: PracticeLevel.values.firstWhere(
    (l) => l.name == j['level'],
    orElse: () => PracticeLevel.beginner,
  ),
  catalogId: j['catalogId'] as String?,
  contributedId: j['contributedId'] as String?,
  uploaderHandle: j['uploaderHandle'] as String?,
  assetPath: (j['assetPath'] as String?) ?? '',
  // Absent from the files written before the cards drew notes.
  openingNotes: j['openingNotes'] as String?,
  timeSig: j['timeSig'] as String?,
  tempoBpm: j['tempoBpm'] as int?,
  measureCount: j['measureCount'] as int?,
  instrument: scoreInstrumentFromWire(j['instrument'] as String?),
);
