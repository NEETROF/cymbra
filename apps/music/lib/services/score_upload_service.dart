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

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:grpc/grpc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../src/grpc/score.pbgrpc.dart' as score;
import '../state/score_catalog.dart'
    show PracticeLevel, ScoreInstrument, scoreInstrumentFromWire;
import 'grpc_client.dart';
import 'rpc_deadlines.dart';
import 'score_bytes_result.dart';

export 'score_bytes_result.dart' show ScoreBytesResult;

part 'score_upload_service.g.dart';

/// The basis on which a user may contribute a score (design 2b). The wire form
/// matches the backend's `rights_basis` check.
enum RightsBasis { author, publicDomain, privateUse }

extension RightsBasisWire on RightsBasis {
  String get wire => switch (this) {
    RightsBasis.author => 'own_work',
    RightsBasis.publicDomain => 'public_domain',
    RightsBasis.privateUse => privateUseWire,
  };
}

/// The wire value of the personal-use basis (change: add-private-score-catalog).
/// A score stored under it stays private forever: the app hides every propose
/// affordance for it, and the server refuses such a proposal on the STORED basis
/// regardless of what a client sends.
const String privateUseWire = 'private_use';

/// A score the signed-in user has contributed. All descriptive metadata is
/// **server-derived** (design 2b) — the app never sends it.
class ContributedScore {
  final String id;
  final String? title;
  final String? composer;
  final PracticeLevel level;
  final DateTime createdAt;
  final int measureCount;
  final String timeSig;
  final int keyFifths;

  // Derived musical facets for the generated cover (null until known).
  final int? minNoteValue;
  final int? tempoBpm;
  final int noteCount;
  final int? lowestMidi;
  final int? highestMidi;

  /// Whether this upload is in the user's favorites (shown on the home screen).
  final bool favorite;

  /// Public-catalog proposal state (change: add-score-catalog-proposal): `null` when
  /// the score has not been proposed, else `pending` / `accepted` / `rejected`.
  final String? proposalStatus;

  /// The moderator's rejection reason, surfaced to the proposer when
  /// [proposalStatus] is `rejected` (null otherwise).
  final String? rejectionReason;

  /// The upload's stored instrument family (change: add-drums-access); `null`
  /// when recorded as `unknown` (no indication is shown).
  final ScoreInstrument? instrument;

  /// The rights basis this score was imported under (change:
  /// add-private-score-catalog). Drives whether a propose affordance is offered
  /// at all — see [isPrivateUse].
  final String? rightsBasis;

  /// The first notes as text (change: add-music-opening-notes), read by
  /// `OpeningNotes.tryParse`; `null` when the server knows none.
  final String? openingNotes;

  /// The collections it is in, newest first (change: extend-music-list-details).
  /// Empty as well when the server does not send them.
  final List<String> collectionIds;

  /// What a player must own to play it, and whether the hi-hat opens (change:
  /// extend-music-catalogue-filters); `null` when unknown or not a drum score.
  final int? kitPieces;
  final bool? hasOpenHiHat;

  const ContributedScore({
    required this.id,
    required this.level,
    required this.createdAt,
    required this.measureCount,
    required this.timeSig,
    required this.keyFifths,
    this.title,
    this.composer,
    this.minNoteValue,
    this.tempoBpm,
    this.noteCount = 0,
    this.lowestMidi,
    this.highestMidi,
    this.favorite = true,
    this.proposalStatus,
    this.rejectionReason,
    this.instrument,
    this.rightsBasis,
    this.openingNotes,
    this.collectionIds = const [],
    this.kitPieces,
    this.hasOpenHiHat,
  });

  /// Whether this contribution has been proposed to the public catalog.
  bool get isProposed => proposalStatus != null;

  /// Whether this score was imported for the owner's strictly personal use, and
  /// so can never be shared or proposed (change: add-private-score-catalog).
  bool get isPrivateUse => rightsBasis == privateUseWire;
}

/// A named grouping of the caller's own uploads (change:
/// add-private-score-catalog). Tag-like: a score may sit in several collections.
class ScoreCollection {
  final String id;
  final String name;
  final DateTime createdAt;

  const ScoreCollection({
    required this.id,
    required this.name,
    required this.createdAt,
  });
}

/// The caller's remaining upload allowance in the current rolling window
/// (change: add-private-score-catalog). Read before a batch import so the flow
/// can say up front how many of the selected files can actually land.
class UploadAllowance {
  final int remaining;
  final int max;
  final int windowDays;

  const UploadAllowance({
    required this.remaining,
    required this.max,
    required this.windowDays,
  });
}

/// Seam over the backend `ScoreService` — the app's contribution surface. Every
/// call is bearer-authenticated; the production impl refreshes transparently on
/// `UNAUTHENTICATED`. Tests override the provider with an in-memory fake.
/// Failures throw `AuthException` (see auth_service.dart).
abstract class ScoreUploadService {
  /// Upload a contribution. The bytes, chosen [level], and rights attestation are
  /// sent; [fallbackTitle]/[fallbackComposer] are used by the server ONLY when the
  /// file itself carries none (a parsed value always wins). The returned record
  /// carries the effective server-side metadata.
  Future<ContributedScore> upload({
    required Uint8List data,
    required String filename,
    required PracticeLevel level,
    required RightsBasis rightsBasis,
    required bool rightsAck,
    String? fallbackTitle,
    String? fallbackComposer,
  });

  /// The caller's own contributed scores, newest first.
  Future<List<ContributedScore>> listMyScores();

  /// The caller's remaining upload allowance (change: add-private-score-catalog).
  Future<UploadAllowance> uploadAllowance();

  /// The caller's own uploads inside one of their collections, in the
  /// collection's own newest-added-first order (change:
  /// add-private-score-catalog).
  Future<List<ContributedScore>> listMyScoresInCollection(String collectionId);

  /// The caller's collections, newest first.
  Future<List<ScoreCollection>> listCollections();

  /// Create a collection. A name the caller already uses (case-insensitively)
  /// throws `AuthException(AuthError.alreadyExists)`.
  Future<ScoreCollection> createCollection(String name);

  /// Rename one of the caller's collections.
  Future<void> renameCollection(String id, String name);

  /// Delete one of the caller's collections. No score is ever deleted with it.
  Future<void> deleteCollection(String id);

  /// Put one of the caller's scores in one of their collections. Idempotent.
  Future<void> addToCollection(String collectionId, String scoreId);

  /// Take a score out of a collection. Idempotent.
  Future<void> removeFromCollection(String collectionId, String scoreId);

  /// Propose one of the caller's private scores to the public catalog (change:
  /// add-score-catalog-proposal). Requires a licence declaration + right-to-distribute
  /// [attestation]. [resubmissionNote] is required only when re-proposing a score whose
  /// prior proposal was rejected (it reopens that catalog entry). Throws on a server
  /// refusal (duplicate/already-proposed/missing attestation) so the caller can localise.
  Future<void> propose({
    required String scoreId,
    required String license,
    required bool attestation,
    String attribution = '',
    String? resubmissionNote,
  });

  /// Delete one of the caller's contributed scores.
  Future<void> deleteScore(String id);

  /// Favorite / un-favorite one of the caller's uploads (home visibility).
  /// Un-favoriting never deletes the upload.
  Future<void> setFavorite(String id, bool favorite);

  /// Fetch a contributed score's bytes to open it in the player — the
  /// backend-backed byte source paralleling [ScoreAssetSource] (task 6.3). When
  /// [ifNoneMatch] still matches the stored content hash the backend returns
  /// `unchanged` with no payload (change: add-offline-score-cache).
  Future<ScoreBytesResult> fetchScoreBytes(String id, {String? ifNoneMatch});
}

/// Maps a backend level string to [PracticeLevel]; defaults to beginner.
PracticeLevel practiceLevelFromWire(String s) => switch (s) {
  'intermediate' => PracticeLevel.intermediate,
  'advanced' => PracticeLevel.advanced,
  _ => PracticeLevel.beginner,
};

/// Production [ScoreUploadService] over the generated `ScoreServiceClient`.
/// Protected calls run through [authedCall] so a stale access token is refreshed
/// once and the call retried transparently (mirrors [GrpcAccountService]).
class GrpcScoreUploadService implements ScoreUploadService {
  GrpcScoreUploadService({
    required ClientChannel channel,
    required AuthedRunner authed,
    RpcDeadlines deadlines = const RpcDeadlines(),
  }) : _client = score.ScoreServiceClient(channel, interceptors: [deadlines]),
       _authed = authed;

  final score.ScoreServiceClient _client;
  final AuthedRunner _authed;

  ScoreCollection _toCollection(score.ScoreCollection c) => ScoreCollection(
    id: c.id,
    name: c.name,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      c.createdAt.toInt() * 1000,
      isUtc: true,
    ),
  );

  ContributedScore _toScore(score.ScoreRecord r) => ContributedScore(
    id: r.id,
    title: r.hasTitle() ? r.title : null,
    composer: r.hasComposer() ? r.composer : null,
    level: practiceLevelFromWire(r.level),
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      r.createdAt.toInt() * 1000,
      isUtc: true,
    ),
    measureCount: r.measureCount,
    timeSig: r.timeSig,
    keyFifths: r.keyFifths,
    minNoteValue: r.hasMinNoteValue() ? r.minNoteValue : null,
    tempoBpm: r.hasTempoBpm() ? r.tempoBpm : null,
    noteCount: r.noteCount,
    lowestMidi: r.hasLowestMidi() ? r.lowestMidi : null,
    highestMidi: r.hasHighestMidi() ? r.highestMidi : null,
    favorite: r.favorite,
    proposalStatus: r.hasProposalStatus() ? r.proposalStatus : null,
    rejectionReason: r.hasRejectionReason() ? r.rejectionReason : null,
    instrument: scoreInstrumentFromWire(
      r.hasInstrument() ? r.instrument : null,
    ),
    rightsBasis: r.rightsBasis.isEmpty ? null : r.rightsBasis,
    openingNotes: r.hasOpeningNotes() ? r.openingNotes : null,
    collectionIds: List.unmodifiable(r.collectionIds),
    kitPieces: r.hasKitPieces() ? r.kitPieces : null,
    hasOpenHiHat: r.hasHasOpenHiHat() ? r.hasOpenHiHat : null,
  );

  @override
  Future<ContributedScore> upload({
    required Uint8List data,
    required String filename,
    required PracticeLevel level,
    required RightsBasis rightsBasis,
    required bool rightsAck,
    String? fallbackTitle,
    String? fallbackComposer,
  }) => _authed(
    (bearer) async => _toScore(
      await _client.uploadScore(
        score.UploadScoreRequest(
          data: data,
          filename: filename,
          level: level.name,
          rightsBasis: rightsBasis.wire,
          rightsAck: rightsAck,
          fallbackTitle: fallbackTitle,
          fallbackComposer: fallbackComposer,
        ),
        options: bearerOptions(bearer),
      ),
    ),
  );

  @override
  Future<List<ContributedScore>> listMyScores() => _authed((bearer) async {
    final resp = await _client.listMyScores(
      score.ListMyScoresRequest(),
      options: bearerOptions(bearer),
    );
    return resp.scores.map(_toScore).toList();
  });

  @override
  Future<UploadAllowance> uploadAllowance() => _authed((bearer) async {
    final resp = await _client.getUploadAllowance(
      score.GetUploadAllowanceRequest(),
      options: bearerOptions(bearer),
    );
    return UploadAllowance(
      remaining: resp.remaining,
      max: resp.max,
      windowDays: resp.windowDays,
    );
  });

  @override
  Future<List<ContributedScore>> listMyScoresInCollection(
    String collectionId,
  ) => _authed((bearer) async {
    final resp = await _client.listMyScores(
      score.ListMyScoresRequest(collectionId: collectionId),
      options: bearerOptions(bearer),
    );
    return resp.scores.map(_toScore).toList();
  });

  @override
  Future<List<ScoreCollection>> listCollections() => _authed((bearer) async {
    final resp = await _client.listScoreCollections(
      score.ListScoreCollectionsRequest(),
      options: bearerOptions(bearer),
    );
    return resp.collections.map(_toCollection).toList();
  });

  @override
  Future<ScoreCollection> createCollection(String name) =>
      _authed((bearer) async {
        final resp = await _client.createScoreCollection(
          score.CreateScoreCollectionRequest(name: name),
          options: bearerOptions(bearer),
        );
        return _toCollection(resp.collection);
      });

  @override
  Future<void> renameCollection(String id, String name) =>
      _authed<void>((bearer) async {
        await _client.renameScoreCollection(
          score.RenameScoreCollectionRequest(id: id, name: name),
          options: bearerOptions(bearer),
        );
      });

  @override
  Future<void> deleteCollection(String id) => _authed<void>((bearer) async {
    await _client.deleteScoreCollection(
      score.DeleteScoreCollectionRequest(id: id),
      options: bearerOptions(bearer),
    );
  });

  @override
  Future<void> addToCollection(String collectionId, String scoreId) =>
      _authed<void>((bearer) async {
        await _client.addScoreToCollection(
          score.AddScoreToCollectionRequest(
            collectionId: collectionId,
            scoreId: scoreId,
          ),
          options: bearerOptions(bearer),
        );
      });

  @override
  Future<void> removeFromCollection(String collectionId, String scoreId) =>
      _authed<void>((bearer) async {
        await _client.removeScoreFromCollection(
          score.RemoveScoreFromCollectionRequest(
            collectionId: collectionId,
            scoreId: scoreId,
          ),
          options: bearerOptions(bearer),
        );
      });

  @override
  Future<void> propose({
    required String scoreId,
    required String license,
    required bool attestation,
    String attribution = '',
    String? resubmissionNote,
  }) => _authed<void>((bearer) async {
    await _client.proposeScore(
      score.ProposeScoreRequest(
        scoreId: scoreId,
        license: license,
        rightsAck: attestation,
        attribution: attribution.isEmpty ? null : attribution,
        resubmissionNote: (resubmissionNote == null || resubmissionNote.isEmpty)
            ? null
            : resubmissionNote,
      ),
      options: bearerOptions(bearer),
    );
  });

  @override
  Future<void> deleteScore(String id) => _authed<void>((bearer) async {
    await _client.deleteScore(
      score.DeleteScoreRequest(id: id),
      options: bearerOptions(bearer),
    );
  });

  @override
  Future<void> setFavorite(String id, bool favorite) =>
      _authed<void>((bearer) async {
        await _client.setScoreFavorite(
          score.SetScoreFavoriteRequest(id: id, favorite: favorite),
          options: bearerOptions(bearer),
        );
      });

  @override
  Future<ScoreBytesResult> fetchScoreBytes(String id, {String? ifNoneMatch}) =>
      _authed((bearer) async {
        final resp = await _client.getScoreBytes(
          score.GetScoreBytesRequest(id: id, ifNoneMatch: ifNoneMatch),
          options: bearerOptions(bearer),
        );
        return ScoreBytesResult(
          data: resp.unchanged ? null : Uint8List.fromList(resp.data),
          etag: resp.etag,
          unchanged: resp.unchanged,
        );
      });
}

/// Production score-upload-service provider. Override in tests with a fake.
@Riverpod(keepAlive: true)
ScoreUploadService scoreUploadService(Ref ref) => GrpcScoreUploadService(
  channel: ref.watch(cymbraChannelProvider),
  authed: ref.watch(authedRunnerProvider),
  deadlines: ref.watch(rpcDeadlinesProvider),
);
