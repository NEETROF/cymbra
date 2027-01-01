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
import 'package:grpc/grpc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../src/grpc/score.pbgrpc.dart' as score;
import '../state/saved_catalog_scores.dart' show catalogEntryFromHit;
import '../state/score_catalog.dart';
import 'catalog_service.dart' show catalogHitFromWire;
import 'grpc_client.dart';
import 'rpc_deadlines.dart';

part 'catalogue_filing_service.g.dart';

@riverpod
CatalogueFilingService catalogueFilingService(Ref ref) => GrpcCatalogueFilingService(
        channel: ref.watch(cymbraChannelProvider),
        authed: ref.watch(authedRunnerProvider),
        deadlines: ref.watch(rpcDeadlinesProvider),
      );

/// The pieces of the public catalogue that the player put in collections.
abstract class CatalogueFilingService {
  /// Each filed piece once, with the collections it is in, last filed first.
  Future<List<CatalogEntry>> list();

  Future<void> add(String collectionId, CatalogEntry piece);

  Future<void> remove(String collectionId, CatalogEntry piece);
}

class GrpcCatalogueFilingService implements CatalogueFilingService {
  GrpcCatalogueFilingService({
    required ClientChannel channel,
    required AuthedRunner authed,
    RpcDeadlines deadlines = const RpcDeadlines(),
  }) : _client = score.ScoreServiceClient(channel, interceptors: [deadlines]),
       _authed = authed;

  final score.ScoreServiceClient _client;
  final AuthedRunner _authed;

  @override
  Future<List<CatalogEntry>> list() => _authed((bearer) async {
    try {
      final answer = await _client.listFiledCatalogScores(
        score.ListFiledCatalogScoresRequest(),
        options: bearerOptions(bearer),
      );
      return [
        for (final filed in answer.scores)
          catalogEntryFromHit(
            catalogHitFromWire(filed.hit),
          ).filedIn([...filed.collectionIds]),
      ];
    } on GrpcError catch (e) {
      // A server without this call holds no filed piece; the shelf still shows.
      if (e.code == StatusCode.unimplemented) return const [];
      rethrow;
    }
  });

  @override
  Future<void> add(String collectionId, CatalogEntry piece) =>
      _authed<void>((bearer) async {
        await _client.addCatalogScoreToCollection(
          score.AddCatalogScoreToCollectionRequest(
            collectionId: collectionId,
            catalogId: piece.catalogId,
          ),
          options: bearerOptions(bearer),
        );
      });

  @override
  Future<void> remove(String collectionId, CatalogEntry piece) =>
      _authed<void>((bearer) async {
        await _client.removeCatalogScoreFromCollection(
          score.RemoveCatalogScoreFromCollectionRequest(
            collectionId: collectionId,
            catalogId: piece.catalogId,
          ),
          options: bearerOptions(bearer),
        );
      });
}
