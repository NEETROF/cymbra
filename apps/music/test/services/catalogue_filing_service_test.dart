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
import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';
import 'package:mockito/annotations.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/catalogue_filing_service.dart';
import 'package:music/services/grpc_client.dart';
import 'package:music/services/token_refresher.dart';
import 'package:music/src/grpc/score.pbgrpc.dart' as score;

import '../support/auth_fakes.dart';
@GenerateNiceMocks([MockSpec<TokenRefresher>()])
import 'catalogue_filing_service_test.mocks.dart';

class _Server extends score.ScoreServiceBase {
  _Server({this.error});
  final GrpcError? error;
  final List<String> calls = [];

  @override
  Future<score.AddCatalogScoreToCollectionResponse> addCatalogScoreToCollection(
    ServiceCall call,
    score.AddCatalogScoreToCollectionRequest request,
  ) async {
    calls.add('add ${request.catalogId} ${request.collectionId}');
    return score.AddCatalogScoreToCollectionResponse();
  }

  @override
  Future<score.RemoveCatalogScoreFromCollectionResponse>
  removeCatalogScoreFromCollection(
    ServiceCall call,
    score.RemoveCatalogScoreFromCollectionRequest request,
  ) async {
    calls.add('remove ${request.catalogId} ${request.collectionId}');
    return score.RemoveCatalogScoreFromCollectionResponse();
  }

  @override
  Future<score.ListFiledCatalogScoresResponse> listFiledCatalogScores(
    ServiceCall call,
    score.ListFiledCatalogScoresRequest request,
  ) async {
    if (error case final error?) throw error;
    return score.ListFiledCatalogScoresResponse(
      scores: [
        score.FiledCatalogScore(
          hit: score.CatalogHit(id: 'k1', title: 'Lettre à Élise'),
          collectionIds: ['c2', 'c1'],
        ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<GrpcCatalogueFilingService> service(_Server implementation) async {
    final server = Server.create(services: [implementation]);
    await server.serve(address: 'localhost', port: 0);
    final channel = ClientChannel(
      'localhost',
      port: server.port!,
      options: const ChannelOptions(credentials: ChannelCredentials.insecure()),
    );
    addTearDown(() async {
      await channel.shutdown();
      await server.shutdown();
    });
    return GrpcCatalogueFilingService(
      channel: channel,
      authed: AuthedRunner(
        tokenStore: FakeTokenStore(),
        refresher: MockTokenRefresher(),
      ),
    );
  }

  test('files, lists and takes out a piece of the catalogue', () async {
    final server = _Server();
    final s = await service(server);
    final piece = (await s.list()).single;
    expect(piece.title, 'Lettre à Élise');
    expect(piece.catalogId, 'k1');
    expect(piece.collectionIds, ['c2', 'c1']);
    await s.add('c3', piece);
    await s.remove('c1', piece);
    expect(server.calls, ['add k1 c3', 'remove k1 c1']);
  });

  test('a server without the calls holds no filed piece', () async {
    final s = await service(_Server(error: const GrpcError.unimplemented()));
    expect(await s.list(), isEmpty);
  });

  test('another error is not taken for an answer', () async {
    final s = await service(_Server(error: const GrpcError.unavailable()));
    await expectLater(s.list(), throwsA(isA<AuthException>()));
  });
}
