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
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:grpc/grpc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../src/grpc/score.pbgrpc.dart' as score;
import '../state/catalog_entry_json.dart';
import '../state/saved_catalog_scores.dart' show catalogEntryFromHit;
import '../state/score_catalog.dart';
import 'catalog_service.dart' show catalogHitFromWire;
import 'grpc_client.dart';
import 'preferences_service.dart';
import 'rpc_deadlines.dart';

part 'catalogue_filing_service.g.dart';

/// Keeps the filed pieces on this device, to try the screens against a server
/// that does not have the calls yet. Only builds made for a trial set it.
const _onDevice = bool.fromEnvironment('FILING_ON_DEVICE');

@riverpod
CatalogueFilingService catalogueFilingService(Ref ref) => _onDevice
    ? OnDeviceFilingService(ref.watch(preferencesServiceProvider))
    : GrpcCatalogueFilingService(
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

class OnDeviceFilingService implements CatalogueFilingService {
  OnDeviceFilingService(this._preferences);

  final PreferencesService _preferences;

  static const prefsKey = 'trial.filed_catalogue_pieces';

  @override
  Future<List<CatalogEntry>> list() async {
    final stored = await _preferences.getString(prefsKey);
    if (stored == null) return const [];
    return [
      for (final piece in jsonDecode(stored) as List<dynamic>)
        _read(piece as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> add(String collectionId, CatalogEntry piece) =>
      _change(piece, (ids) => {collectionId, ...ids});

  @override
  Future<void> remove(String collectionId, CatalogEntry piece) =>
      _change(piece, (ids) => ids.difference({collectionId}));

  Future<void> _change(
    CatalogEntry piece,
    Set<String> Function(Set<String> ids) change,
  ) async {
    final all = await list();
    final before = all.where((e) => e.id == piece.id).firstOrNull;
    final ids = change({...?before?.collectionIds});
    final next = [
      if (ids.isNotEmpty) piece.filedIn([...ids]),
      for (final e in all)
        if (e.id != piece.id) e,
    ];
    await _preferences.setString(
      prefsKey,
      jsonEncode([for (final e in next) _write(e)]),
    );
  }

  static Map<String, dynamic> _write(CatalogEntry e) => {
    ...catalogEntryToJson(e),
    'collectionIds': e.collectionIds,
    'source': e.source,
    'arranger': e.arranger,
    'minNoteValue': e.minNoteValue,
    'lowestMidi': e.lowestMidi,
    'highestMidi': e.highestMidi,
    'measureCount': e.measureCount,
    'kitPieces': e.kitPieces,
    'hasPreview': e.hasPreview,
  };

  static CatalogEntry _read(Map<String, dynamic> j) {
    final e = catalogEntryFromJson(j);
    return CatalogEntry(
      id: e.id,
      title: e.title,
      composer: e.composer,
      localizedNames: e.localizedNames,
      level: e.level,
      catalogId: e.catalogId,
      openingNotes: e.openingNotes,
      timeSig: e.timeSig,
      tempoBpm: e.tempoBpm,
      instrument: e.instrument,
      collectionIds: (j['collectionIds'] as List<dynamic>).cast<String>(),
      source: j['source'] as String?,
      arranger: j['arranger'] as String?,
      minNoteValue: j['minNoteValue'] as int?,
      lowestMidi: j['lowestMidi'] as int?,
      highestMidi: j['highestMidi'] as int?,
      measureCount: j['measureCount'] as int?,
      kitPieces: j['kitPieces'] as int?,
      hasPreview: j['hasPreview'] as bool? ?? false,
    );
  }
}
