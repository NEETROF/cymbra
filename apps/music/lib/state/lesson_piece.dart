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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../courses/course_manifest.dart';
import '../services/catalog_service.dart';
import 'saved_catalog_scores.dart';
import 'score_catalog.dart';

part 'lesson_piece.g.dart';

/// The piece a step of a lesson names (change: add-music-piece-lessons), or null
/// when it is unknown or cannot be reached.
@riverpod
Future<CatalogEntry?> lessonStepPiece(Ref ref, PieceScoreRef score) async {
  if (score.bundled case final id?) return lessonPiece(id);
  if (score.catalog case final id?) {
    try {
      return catalogEntryFromHit(
        await ref.watch(catalogScoreLookupProvider).getCatalogScore(id),
      );
    } catch (_) {
      return null;
    }
  }
  return null;
}
