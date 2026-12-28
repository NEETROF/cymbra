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

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';
import 'package:mockito/annotations.dart';
import 'package:music/services/grpc_client.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/services/token_refresher.dart';
import 'package:music/src/grpc/play.pbgrpc.dart' as play;
import 'package:music/src/grpc/score.pb.dart' as score;
import 'package:music/state/score_catalog.dart';

import '../support/auth_fakes.dart';
@GenerateNiceMocks([MockSpec<TokenRefresher>()])
import 'played_pieces_service_test.mocks.dart';

/// Answers the played pieces, and nothing else: an older server has no answer.
class _Server extends Service {
  _Server(this.pieces) {
    final pieces = this.pieces;
    if (pieces == null) return;
    $addMethod(
      ServiceMethod<
        play.ListPlayedPiecesRequest,
        play.ListPlayedPiecesResponse
      >(
        'ListPlayedPieces',
        (_, _) async => play.ListPlayedPiecesResponse(pieces: pieces),
        false,
        false,
        play.ListPlayedPiecesRequest.fromBuffer,
        (response) => response.writeToBuffer(),
      ),
    );
  }

  final List<play.PlayedPiece>? pieces;

  @override
  String get $name => 'cymbra.music.v1.PlayService';
}

void main() {
  Future<GrpcPlaySyncService> service(List<play.PlayedPiece>? pieces) async {
    final server = Server.create(services: [_Server(pieces)]);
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
    return GrpcPlaySyncService(
      channel: channel,
      authed: AuthedRunner(
        tokenStore: FakeTokenStore(),
        refresher: MockTokenRefresher(),
      ),
    );
  }

  test('each kind of piece becomes what the home can open', () async {
    final s = await service([
      play.PlayedPiece(
        catalogId: 'c1',
        ownScoreId: 'o1',
        lastPlayedAtMs: Int64(5000),
        bestSyncPct: 72,
        card: play.PlayedPieceCard(
          title: 'Song',
          composer: 'Someone',
          localizedNames: [
            score.CatalogLocalizedName(lang: 'fr', title: 'Chanson'),
          ],
          level: 'advanced',
          instrument: 'percussion',
          openingNotes: '1 G2 0 4/4 C5/4',
          timeSig: '4/4',
          tempoBpm: 90,
        ),
      ),
      play.PlayedPiece(
        ownScoreId: 'o2',
        card: play.PlayedPieceCard(title: 'Mine', instrument: 'keyboard'),
      ),
      play.PlayedPiece(includedId: 'ode-to-joy'),
      play.PlayedPiece(includedId: 'not-in-this-version'),
      play.PlayedPiece(),
    ]);
    final pieces = await s.playedPieces();
    expect(
      [for (final p in pieces) p.entry.id],
      ['catalog-c1', 'contrib-o2', 'ode-to-joy'],
    );

    final song = pieces.first;
    expect(song.otherId, 'contrib-o1');
    expect(song.best, 72);
    expect(song.playedAt, DateTime.fromMillisecondsSinceEpoch(5000));
    expect(song.entry.catalogId, 'c1');
    expect(song.entry.contributedId, isNull);
    expect(song.entry.titleIn('fr'), 'Chanson');
    expect(song.entry.level, PracticeLevel.advanced);
    expect(song.entry.instrument, ScoreInstrument.percussion);
    expect(song.entry.openingNotes, '1 G2 0 4/4 C5/4');
    expect(song.entry.timeSig, '4/4');
    expect(song.entry.tempoBpm, 90);

    expect(pieces[1].entry.contributedId, 'o2');
    expect(pieces[1].otherId, isNull);
    expect(pieces[1].best, isNull);
    expect(pieces.last.entry.assetPath, isNotEmpty);
  });

  test('a server without the call is an error, not an empty list', () async {
    final s = await service(null);
    await expectLater(s.playedPieces(), throwsA(anything));
  });
}
