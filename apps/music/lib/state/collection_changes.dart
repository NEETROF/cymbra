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
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/catalogue_filing_service.dart';
import '../services/score_upload_service.dart';
import 'score_catalog.dart';
import 'score_collections.dart';

part 'collection_changes.freezed.dart';
part 'collection_changes.g.dart';

/// A change of the player's collections that the server accepted.
@freezed
sealed class CollectionChange with _$CollectionChange {
  const factory CollectionChange.created(ScoreCollection collection) =
      CollectionCreated;
  const factory CollectionChange.renamed() = CollectionRenamed;
  const factory CollectionChange.deleted() = CollectionDeleted;

  /// A score put in and taken out of collections.
  const factory CollectionChange.filed({
    required CatalogEntry entry,
    required List<ScoreCollection> added,
    required List<ScoreCollection> removed,

    /// Puts back what an earlier change did: nothing left to say or to undo.
    @Default(false) bool undo,
  }) = CollectionFiled;
}

@freezed
abstract class CollectionChangesState with _$CollectionChangesState {
  const factory CollectionChangesState({
    @Default(false) bool busy,
    CollectionError? error,

    /// The last change, and a number that goes up with each one, so two equal
    /// changes are told apart.
    CollectionChange? done,
    @Default(0) int doneSeq,
  }) = _CollectionChangesState;
}

/// Changes the player's collections. The windows start an action and follow
/// this state; none waits for its result.
///
/// Kept alive: a window may close before the server answers.
@Riverpod(keepAlive: true)
class CollectionChanges extends _$CollectionChanges {
  @override
  CollectionChangesState build() => const CollectionChangesState();

  Future<void> create(String name) => _run(
    (service) async =>
        CollectionChange.created(await service.createCollection(name.trim())),
  );

  Future<void> rename(String id, String name) => _run((service) async {
    await service.renameCollection(id, name.trim());
    return const CollectionChange.renamed();
  });

  /// Deletes the collection; its scores stay.
  Future<void> delete(String id) => _run((service) async {
    await service.deleteCollection(id);
    return const CollectionChange.deleted();
  });

  /// Files one of the player's scores, or a piece of the public catalogue.
  Future<void> file(
    CatalogEntry entry, {
    List<ScoreCollection> added = const [],
    List<ScoreCollection> removed = const [],
    bool undo = false,
  }) => _run((service) async {
    final own = entry.contributedId;
    final catalogue = ref.read(catalogueFilingServiceProvider);
    for (final c in added) {
      await (own == null
          ? catalogue.add(c.id, entry)
          : service.addToCollection(c.id, own));
    }
    for (final c in removed) {
      await (own == null
          ? catalogue.remove(c.id, entry)
          : service.removeFromCollection(c.id, own));
    }
    return CollectionChange.filed(
      entry: entry,
      added: added,
      removed: removed,
      undo: undo,
    );
  });

  /// Puts a score back where it was.
  Future<void> takeBack(CollectionFiled change) => file(
    change.entry,
    added: change.removed,
    removed: change.added,
    undo: true,
  );

  void forgetError() => state = state.copyWith(error: null);

  Future<void> _run(
    Future<CollectionChange> Function(ScoreUploadService service) action,
  ) async {
    if (state.busy) return;
    final revision = ref.read(collectionsRevisionProvider.notifier);
    state = state.copyWith(busy: true, error: null);
    try {
      final done = await action(ref.read(scoreUploadServiceProvider));
      state = state.copyWith(
        busy: false,
        done: done,
        doneSeq: state.doneSeq + 1,
      );
    } catch (e) {
      debugPrint('collections: change refused: $e');
      state = state.copyWith(busy: false, error: collectionErrorOf(e));
    }
    // Also after a failure: part of a filing may have gone through.
    revision.bump();
  }
}
