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
import 'package:music/state/account_pieces.dart';
import 'package:music/state/play_session_envelope.dart';
import 'package:music/state/practice_places.dart';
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
    $addMethod(
      ServiceMethod<play.SetPlacesRequest, play.SetPlacesResponse>(
        'SetPlaces',
        (_, request) async {
          places.addAll((await request).changes);
          return play.SetPlacesResponse();
        },
        false,
        false,
        play.SetPlacesRequest.fromBuffer,
        (response) => response.writeToBuffer(),
      ),
    );
    $addMethod(
      ServiceMethod<play.RecordPracticeRequest, play.RecordPracticeResponse>(
        'RecordPractice',
        (_, request) async {
          runs.add((await request).run);
          return play.RecordPracticeResponse();
        },
        false,
        false,
        play.RecordPracticeRequest.fromBuffer,
        (response) => response.writeToBuffer(),
      ),
    );
  }

  final List<play.PlaceChange> places = [];
  final List<play.PieceRun> runs = [];

  final List<play.PlayedPiece>? pieces;

  @override
  String get $name => 'cymbra.music.v1.PlayService';
}

/// Ode to Joy, included in the app.
const _ode = '01a2a827-6782-71a3-8fa4-37b4e780d276';

void main() {
  late _Server answers;

  Future<GrpcPlaySyncService> service(List<play.PlayedPiece>? pieces) async {
    answers = _Server(pieces);
    final server = Server.create(services: [answers]);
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
      play.PlayedPiece(includedId: _ode),
      play.PlayedPiece(includedId: 'twinkle'),
      play.PlayedPiece(),
    ]);
    final pieces = await s.playedPieces();
    expect(
      [for (final p in pieces) p.entry.id],
      ['catalog-c1', 'contrib-o2', 'catalog-$_ode'],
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

  test('the runs and the place of a piece are read', () async {
    final s = await service([
      play.PlayedPiece(
        includedId: _ode,
        progress: play.PieceProgress(
          bestMasteringPct: 91,
          oneHanded: true,
          runCount: 25,
          partBests: [
            for (final way in play.PlayedWay.values)
              play.PartBest(way: way, score: 40, mutedKitPieces: ['kick']),
          ],
          tries: [
            for (final way in play.PlayedWay.values)
              play.RunTry(
                sessionId: way.name,
                playedAtMs: Int64(7000),
                score: 50,
                way: way,
                mutedKitPieces: ['kick'],
              ),
          ],
          place: play.PlaceState(held: true, changedAtMs: Int64(9000)),
        ),
      ),
      play.PlayedPiece(includedId: _ode),
    ]);
    final pieces = await s.playedPieces();
    expect(pieces.last.progress, isNull, reason: 'an older server');
    final progress = pieces.first.progress!;
    expect(progress.bestMastering, 91);
    expect(progress.oneHanded, isTrue);
    expect(progress.runCount, 25);
    expect(
      [for (final p in progress.partBests) PlayedWay.of(p.part)],
      [PlayedWay.rightHand, PlayedWay.leftHand, PlayedWay.partOfKit],
    );
    expect(progress.partBests.last.part.muted, {'kick'});
    expect(
      [for (final t in progress.tries) t.way],
      [
        PlayedWay.whole, PlayedWay.whole, PlayedWay.rightHand, //
        PlayedWay.leftHand, PlayedWay.partOfKit,
      ],
    );
    expect(progress.tries.last.muted, {'kick'});
    expect(progress.tries.first.at.millisecondsSinceEpoch, 7000);
    expect(progress.place, (
      held: true,
      changedAt: DateTime.fromMillisecondsSinceEpoch(9000),
      startedAt: null,
    ));
  });

  test('places and what a run counts for are sent', () async {
    final s = await service([]);
    await s.setPlaces([
      PlaceChange(
        scoreId: 'a',
        held: true,
        changedAt: DateTime.fromMillisecondsSinceEpoch(9000),
        startedAt: DateTime.fromMillisecondsSinceEpoch(8000),
      ),
      PlaceChange(
        scoreId: 'b',
        held: false,
        changedAt: DateTime.fromMillisecondsSinceEpoch(9000),
      ),
    ]);
    expect([for (final p in answers.places) p.scoreId], ['a', 'b']);
    expect(answers.places.first.state.startedAtMs.toInt(), 8000);
    expect(answers.places.last.state.held, isFalse);
    expect(answers.places.last.state.hasStartedAtMs(), isFalse);

    for (final (hand, muted) in [
      ('right', <String>{}),
      ('left', <String>{}),
      (null, {'kick'}),
    ]) {
      await s.recordPractice(
        PlaySessionEnvelope(
          sessionId: 's',
          userId: 'u',
          scoreId: 'a',
          playedAtMs: 1,
          tzOffsetMinutes: 0,
          overallSyncPct: 0,
          sessionResultJson: '',
          isPractice: true,
          run: RunCount(
            score: 64,
            part: (hand: hand, muted: muted),
            atSpeed: true,
            withoutWait: false,
          ),
        ),
      );
    }
    expect(
      [for (final run in answers.runs) run.way],
      [
        play.PlayedWay.PLAYED_WAY_RIGHT_HAND,
        play.PlayedWay.PLAYED_WAY_LEFT_HAND,
        play.PlayedWay.PLAYED_WAY_PART_OF_KIT,
      ],
    );
    expect(answers.runs.last.mutedKitPieces, ['kick']);
    expect(answers.runs.last.score, 64);
    expect(answers.runs.last.atSpeed, isTrue);
  });

  test('a server without the call is an error, not an empty list', () async {
    final s = await service(null);
    await expectLater(s.playedPieces(), throwsA(anything));
  });
}
