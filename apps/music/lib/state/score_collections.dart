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
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/auth_service.dart';
import '../services/catalogue_filing_service.dart';
import '../services/score_upload_service.dart';
import 'session_notifier.dart';

import 'music_data_epoch.dart';
import 'saved_catalog_scores.dart';
import 'score_catalog.dart';

part 'score_collections.g.dart';

/// Why a collection mutation failed, in terms the UI can localize (change:
/// add-private-score-catalog). The raw exception never reaches a screen.
enum CollectionError {
  /// The caller already has a collection with that name (case-insensitively).
  nameTaken,

  /// The name was empty or too long.
  invalidName,

  /// Anything else — transport, session, server.
  failed,
}

/// Maps a service failure onto a typed, localizable reason.
CollectionError collectionErrorOf(Object error) {
  if (error is AuthException) {
    return switch (error.error) {
      AuthError.alreadyExists => CollectionError.nameTaken,
      AuthError.invalidArgument => CollectionError.invalidName,
      _ => CollectionError.failed,
    };
  }
  return CollectionError.failed;
}

/// Goes up after each change the server accepted, so what depends on the
/// collections reads itself again.
@riverpod
class CollectionsRevision extends _$CollectionsRevision {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

/// The caller's collections, newest first. The server is the source of truth:
/// the list is read again after every change, which is also what makes a
/// collection created on one device appear on another.
@riverpod
Future<List<ScoreCollection>> scoreCollections(Ref ref) async {
  ref.watch(musicDataEpochProvider);
  ref.watch(collectionsRevisionProvider);
  if (!ref.watch(canUseOnlineServicesProvider)) return const [];
  return ref.watch(scoreUploadServiceProvider).listCollections();
}

/// The caller's scores inside one collection, in its own order.
@riverpod
Future<List<ContributedScore>> scoresInCollection(
  Ref ref,
  String collectionId,
) {
  ref.watch(musicDataEpochProvider);
  ref.watch(collectionsRevisionProvider);
  return ref
      .watch(scoreUploadServiceProvider)
      .listMyScoresInCollection(collectionId);
}

/// The pieces of the public catalogue the player filed, each with the
/// collections it is in. One that is in none any more is not listed.
@riverpod
Future<List<CatalogEntry>> filedCataloguePieces(Ref ref) async {
  ref.watch(musicDataEpochProvider);
  ref.watch(collectionsRevisionProvider);
  if (!ref.watch(canUseOnlineServicesProvider)) return const [];
  final service = ref.watch(catalogueFilingServiceProvider);
  final collections = await ref.watch(scoreCollectionsProvider.future);
  final pieces = await service.list();
  return [
    for (final piece in pieces)
      if ([
            for (final c in collections)
              if (piece.collectionIds.contains(c.id)) c.id,
          ]
          case final ids when ids.isNotEmpty)
        piece.filedIn(ids),
  ];
}

/// How many catalogue pieces leave "Mes partitions" if this collection is
/// deleted: the ones in no other collection that are not favourites either.
/// Null while the favourites are not known and could make a difference.
@riverpod
int? piecesLeavingWith(Ref ref, String collectionId) {
  final only = [
    for (final piece
        in ref.watch(filedCataloguePiecesProvider).valueOrNull ??
            const <CatalogEntry>[])
      if (piece.collectionIds.every((id) => id == collectionId))
        piece.catalogId,
  ];
  if (only.isEmpty) return 0;
  final saved = ref.watch(savedCatalogScoresProvider).valueOrNull;
  if (saved == null) return null;
  final favorites = {for (final piece in saved) piece.catalogId};
  return only.where((id) => !favorites.contains(id)).length;
}
