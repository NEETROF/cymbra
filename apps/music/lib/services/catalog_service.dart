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
import '../state/catalog_names.dart';
import '../state/score_catalog.dart'
    show PracticeLevel, ScoreInstrument, scoreInstrumentFromWire;
import 'catalog_access_state.dart';
import 'grpc_client.dart';
import 'rpc_deadlines.dart';
import 'score_bytes_result.dart';
import 'score_upload_service.dart' show practiceLevelFromWire;

export 'catalog_access_state.dart' show CatalogAccessState;
export 'score_bytes_result.dart' show ScoreBytesResult;

part 'catalog_service.g.dart';

/// One public-catalog score as surfaced by search or the saved list —
/// attribution-complete (licence + source), without bytes (fetched separately).
class CatalogHit {
  final String id;
  final String? title;
  final String? composer;

  /// Title and composer by language code, as the server sends them: every
  /// language, so the app can switch without asking again (change:
  /// localize-music-catalog-names).
  final Map<String, LocalizedName> localizedNames;

  /// Difficulty when the catalog carries one; `null` if unleveled.
  final PracticeLevel? level;
  final String license;
  final String source;

  // Attribution + musical facets for the generated cover (null until backfilled).
  final String? arranger;
  final int? minNoteValue;
  final int? tempoBpm;
  final int? noteCount;
  final int? lowestMidi;
  final int? highestMidi;
  final String timeSig;
  final int keyFifths;

  /// Opt-in public "proposé par" credit of a user-proposed catalog score (change:
  /// add-score-catalog-proposal): the proposer's public handle/display name, or
  /// `null` when the score is crawler-ingested or the proposer kept their profile
  /// private (the server gates it fail-closed and never sends the raw id).
  final String? contributorCredit;

  /// A server-rendered audio teaser exists for this piece (change:
  /// add-score-daily-access-rewards): drives the "listen" control of a locked
  /// piece without a probe.
  final bool hasPreview;

  /// The score's stored instrument family (change: add-drums-access); `null`
  /// when the server recorded it as `unknown` (nothing is then shown).
  final ScoreInstrument? instrument;

  /// The first notes as text (change: add-music-opening-notes), read by
  /// `OpeningNotes.tryParse`; `null` when the server knows none.
  final String? openingNotes;

  /// Number of measures (change: extend-music-list-details); `null` when unknown.
  final int? measureCount;

  const CatalogHit({
    required this.id,
    required this.license,
    required this.source,
    this.title,
    this.composer,
    this.localizedNames = const {},
    this.level,
    this.arranger,
    this.minNoteValue,
    this.tempoBpm,
    this.noteCount,
    this.lowestMidi,
    this.highestMidi,
    this.timeSig = '',
    this.keyFifths = 0,
    this.contributorCredit,
    this.hasPreview = false,
    this.instrument,
    this.openingNotes,
    this.measureCount,
  });
}

/// One page of catalog search results plus the offset to fetch the next page and
/// the total number of catalog scores matching the query+filters on the server
/// (independent of this page), so the hub can show the full match count.
class CatalogSearchPage {
  final List<CatalogHit> hits;
  final int nextOffset;
  final int total;

  const CatalogSearchPage({
    required this.hits,
    required this.nextOffset,
    required this.total,
  });
}

/// Seam over the backend `ScoreService`'s Score Hub surface — public-catalog
/// search + the per-user saved library. Every call is bearer-authenticated; the
/// production impl refreshes transparently on `UNAUTHENTICATED`. Tests override
/// the provider with an in-memory fake. Failures throw [AuthException].
/// Musical-facet filters for [CatalogService.search]. Each field `null` = no
/// constraint; a set filter excludes rows whose facet is unknown. Bundled into
/// one object so `search` stays within a sane parameter count.
class CatalogFilters {
  const CatalogFilters({
    this.instrument,
    this.maxNoteValue,
    this.hasChords,
    this.hasTuplets,
    this.hasDotted,
    this.maxAmbitusSemitones,
    this.minBpm,
    this.maxBpm,
    this.minKitPieces,
    this.maxKitPieces,
    this.hasOpenHiHat,
  });

  /// Instrument-family filter (change: add-drums-access): `null` = no
  /// constraint. Replaces the retired boolean piano (grand-staff proxy) filter.
  final ScoreInstrument? instrument;
  final int? maxNoteValue;
  final bool? hasChords;
  final bool? hasTuplets;
  final bool? hasDotted;
  final int? maxAmbitusSemitones;
  final int? minBpm;
  final int? maxBpm;

  /// Pieces of the drum kit a score needs, both ends included, and whether its
  /// hi-hat opens (change: extend-music-catalogue-filters).
  final int? minKitPieces;
  final int? maxKitPieces;
  final bool? hasOpenHiHat;
}

/// One composer proposed while typing, whatever the spellings of the name
/// (change: extend-music-catalogue-filters).
class ComposerSuggestion {
  const ComposerSuggestion({required this.name, required this.author});

  /// The most frequent spelling, to show.
  final String name;

  /// What to search by, to find every spelling.
  final String author;
}

abstract class CatalogService {
  /// Search the public catalog by free-text (title/composer), with optional
  /// [author] (composer) and [level] filters plus musical-facet [filters],
  /// paginated by [limit]/[offset].
  Future<CatalogSearchPage> search({
    String query,
    String? author,
    PracticeLevel? level,
    CatalogFilters filters,
    int limit,
    int offset,
  });

  /// At most five composers of [instrument]'s scores with a word beginning with
  /// [text], the ones with the most scores first.
  Future<List<ComposerSuggestion>> suggestComposers(
    String text, {
    ScoreInstrument? instrument,
  });

  /// Save a catalog score to the caller's library (idempotent).
  Future<void> save(String catalogId);

  /// Remove a saved catalog score from the caller's library (idempotent no-op).
  Future<void> remove(String catalogId);

  /// The caller's saved catalog scores, newest-saved first.
  Future<List<CatalogHit>> listSaved();

  /// Fetch a catalog score's bytes to open it in the player. Accepted-only for a
  /// normal caller (the moderation gate). When [ifNoneMatch] is supplied and still
  /// matches the stored content hash, the backend returns `unchanged` with no
  /// payload so the caller reuses its cached copy (change: add-offline-score-cache).
  Future<ScoreBytesResult> fetchScoreBytes(
    String catalogId, {
    String? ifNoneMatch,
  });

  /// The caller's per-user offline-cache secret — created on first request and
  /// stable thereafter (change: add-offline-score-cache). One input to the app's
  /// local offline-cache key derivation; the same value across the user's devices.
  Future<Uint8List> getOfflineCacheKey();

  /// The caller's daily-access state (change: add-score-daily-access-rewards):
  /// quota, used count, reset instant, day-slot cost, balance and today's opened
  /// ids — one read for the hub/library chip. `null` when the backend has no gate.
  Future<CatalogAccessState?> dailyAccess();

  /// Buy a day-slot for [catalogId] after the user's explicit confirmation
  /// (change: add-score-daily-access-rewards): returns the state after the
  /// purchase. Insufficient balance surfaces as [AuthError.failedPrecondition].
  Future<CatalogAccessState?> unlockForToday(String catalogId);
}

/// One catalog score by id (change: add-music-piece-lessons), for a lesson's
/// piece step that names a catalogue piece. Its own seam, not a member of
/// [CatalogService]: the many fakes of that seam never look a piece up, and
/// `implements` would force each of them to carry a method they do not use.
abstract class CatalogScoreLookup {
  /// Throws when the id is unknown or the server unreachable.
  Future<CatalogHit> getCatalogScore(String catalogId);
}

/// Map the wire access state (change: add-score-daily-access-rewards).
CatalogAccessState accessStateFromWire(score.CatalogAccessState a) =>
    CatalogAccessState(
      enabled: a.enabled,
      locked: a.locked,
      freeQuota: a.freeQuota,
      freeUsed: a.freeUsed,
      resetsAtMs: a.resetsAtMs.toInt(),
      daySlotCost: a.daySlotCost.toInt(),
      spendableBalance: a.spendableBalance.toInt(),
      subscriber: a.subscriber,
      openedToday: List.unmodifiable(a.openedToday),
      paidToday: List.unmodifiable(a.paidToday),
    );

/// Wire form of a [PracticeLevel] for the backend's `level` filter.
String? _levelWire(PracticeLevel? level) => level?.name;

/// The names of a piece in the app's languages, by language.
Map<String, LocalizedName> localizedNamesFromWire(
  Iterable<score.CatalogLocalizedName> names,
) => {
  for (final n in names)
    n.lang: LocalizedName(
      title: n.hasTitle() ? n.title : null,
      composer: n.hasComposer() ? n.composer : null,
    ),
};

/// A piece of the catalogue as the server describes it.
CatalogHit catalogHitFromWire(score.CatalogHit h) => CatalogHit(
  id: h.id,
  title: h.hasTitle() ? h.title : null,
  composer: h.hasComposer() ? h.composer : null,
  localizedNames: localizedNamesFromWire(h.localizedNames),
  level: h.hasLevel() ? practiceLevelFromWire(h.level) : null,
  license: h.license,
  source: h.source,
  arranger: h.hasArranger() ? h.arranger : null,
  minNoteValue: h.hasMinNoteValue() ? h.minNoteValue : null,
  tempoBpm: h.hasTempoBpm() ? h.tempoBpm : null,
  noteCount: h.hasNoteCount() ? h.noteCount : null,
  lowestMidi: h.hasLowestMidi() ? h.lowestMidi : null,
  highestMidi: h.hasHighestMidi() ? h.highestMidi : null,
  timeSig: h.timeSig,
  keyFifths: h.keyFifths,
  contributorCredit: h.hasContributorCredit() && h.contributorCredit.isNotEmpty
      ? h.contributorCredit
      : null,
  hasPreview: h.hasPreview,
  instrument: scoreInstrumentFromWire(h.hasInstrument() ? h.instrument : null),
  openingNotes: h.hasOpeningNotes() ? h.openingNotes : null,
  measureCount: h.hasMeasureCount() && h.measureCount > 0
      ? h.measureCount
      : null,
);

/// Production [CatalogService] over the generated `ScoreServiceClient`. Protected
/// calls run through [authedCall] so a stale access token is refreshed once and
/// the call retried transparently (mirrors [GrpcScoreUploadService]).
class GrpcCatalogService implements CatalogService, CatalogScoreLookup {
  GrpcCatalogService({
    required ClientChannel channel,
    required AuthedRunner authed,
    RpcDeadlines deadlines = const RpcDeadlines(),
  }) : _client = score.ScoreServiceClient(channel, interceptors: [deadlines]),
       _authed = authed;

  final score.ScoreServiceClient _client;
  final AuthedRunner _authed;

  @override
  Future<CatalogHit> getCatalogScore(String catalogId) =>
      _authed((bearer) async {
        final hit = await _client.getCatalogScore(
          score.GetCatalogScoreRequest(catalogId: catalogId),
          options: bearerOptions(bearer),
        );
        return catalogHitFromWire(hit);
      });

  @override
  Future<CatalogSearchPage> search({
    String query = '',
    String? author,
    PracticeLevel? level,
    CatalogFilters filters = const CatalogFilters(),
    int limit = 20,
    int offset = 0,
  }) => _authed((bearer) async {
    final resp = await _client.searchCatalog(
      score.SearchCatalogRequest(
        query: query,
        author: author,
        level: _levelWire(level),
        // The instrument-family filter (change: add-drums-access); unset = no
        // constraint (the backend already withholds what the caller may not see).
        instrument: filters.instrument?.name,
        maxNoteValue: filters.maxNoteValue,
        hasChords: filters.hasChords,
        hasTuplets: filters.hasTuplets,
        hasDotted: filters.hasDotted,
        maxAmbitusSemitones: filters.maxAmbitusSemitones,
        minBpm: filters.minBpm,
        maxBpm: filters.maxBpm,
        minKitPieces: filters.minKitPieces,
        maxKitPieces: filters.maxKitPieces,
        hasOpenHiHat: filters.hasOpenHiHat,
        limit: limit,
        offset: offset,
      ),
      options: bearerOptions(bearer),
    );
    return CatalogSearchPage(
      hits: resp.hits.map(catalogHitFromWire).toList(),
      nextOffset: resp.nextOffset,
      total: resp.total,
    );
  });

  @override
  Future<List<ComposerSuggestion>> suggestComposers(
    String text, {
    ScoreInstrument? instrument,
  }) => _authed((bearer) async {
    final resp = await _client.suggestComposers(
      score.SuggestComposersRequest(text: text, instrument: instrument?.name),
      options: bearerOptions(bearer),
    );
    return [
      for (final c in resp.composers)
        ComposerSuggestion(name: c.name, author: c.author),
    ];
  });

  @override
  Future<void> save(String catalogId) => _authed<void>((bearer) async {
    await _client.saveCatalogScore(
      score.SaveCatalogScoreRequest(catalogId: catalogId),
      options: bearerOptions(bearer),
    );
  });

  @override
  Future<void> remove(String catalogId) => _authed<void>((bearer) async {
    await _client.removeSavedCatalogScore(
      score.RemoveSavedCatalogScoreRequest(catalogId: catalogId),
      options: bearerOptions(bearer),
    );
  });

  @override
  Future<List<CatalogHit>> listSaved() => _authed((bearer) async {
    final resp = await _client.listSavedCatalogScores(
      score.ListSavedCatalogScoresRequest(),
      options: bearerOptions(bearer),
    );
    return resp.hits.map(catalogHitFromWire).toList();
  });

  @override
  Future<ScoreBytesResult> fetchScoreBytes(
    String catalogId, {
    String? ifNoneMatch,
  }) => _authed((bearer) async {
    final resp = await _client.getCatalogScoreBytes(
      score.GetCatalogScoreBytesRequest(
        catalogId: catalogId,
        ifNoneMatch: ifNoneMatch,
      ),
      options: bearerOptions(bearer),
    );
    final access = resp.hasAccess() ? accessStateFromWire(resp.access) : null;
    return ScoreBytesResult(
      // A locked answer carries no bytes (and is not "unchanged").
      data: resp.unchanged || (access?.locked ?? false)
          ? null
          : Uint8List.fromList(resp.data),
      etag: resp.etag,
      unchanged: resp.unchanged,
      access: access,
    );
  });

  @override
  Future<CatalogAccessState?> dailyAccess() => _authed((bearer) async {
    final resp = await _client.getCatalogDailyAccess(
      score.GetCatalogDailyAccessRequest(),
      options: bearerOptions(bearer),
    );
    return resp.hasState() ? accessStateFromWire(resp.state) : null;
  });

  @override
  Future<CatalogAccessState?> unlockForToday(String catalogId) =>
      _authed((bearer) async {
        final resp = await _client.unlockCatalogScoreForToday(
          score.UnlockCatalogScoreForTodayRequest(catalogId: catalogId),
          options: bearerOptions(bearer),
        );
        return resp.hasState() ? accessStateFromWire(resp.state) : null;
      });

  @override
  Future<Uint8List> getOfflineCacheKey() => _authed((bearer) async {
    final resp = await _client.getOfflineCacheKey(
      score.GetOfflineCacheKeyRequest(),
      options: bearerOptions(bearer),
    );
    return Uint8List.fromList(resp.secret);
  });
}

/// Production catalog-service provider. Override in tests with a fake.
@Riverpod(keepAlive: true)
CatalogService catalogService(Ref ref) => GrpcCatalogService(
  channel: ref.watch(cymbraChannelProvider),
  authed: ref.watch(authedRunnerProvider),
  deadlines: ref.watch(rpcDeadlinesProvider),
);

/// Production single-score lookup (change: add-music-piece-lessons). Override
/// in tests with a fake; a piece step that names a catalogue piece reads it.
@Riverpod(keepAlive: true)
CatalogScoreLookup catalogScoreLookup(Ref ref) => GrpcCatalogService(
  channel: ref.watch(cymbraChannelProvider),
  authed: ref.watch(authedRunnerProvider),
  deadlines: ref.watch(rpcDeadlinesProvider),
);
