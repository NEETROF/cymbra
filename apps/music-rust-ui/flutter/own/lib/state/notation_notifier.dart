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

/// Stands in for the app's file: a score is one of the bundled ones, read from
/// the assets, parsed and broken into systems by the engine — the app's last
/// branch, without the catalogue, the offline cache and the daily allowance
/// before it.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/notation_engine.dart';
import '../services/score_asset_source.dart';
import 'notation_data.dart';
import 'score_catalog.dart';

final notationProvider = NotifierProvider.autoDispose<Notation, NotationData>(
  Notation.new,
);

class Notation extends AutoDisposeNotifier<NotationData> {
  static const double _initialWidth = 800;

  static const double _relayoutThreshold = 8;

  @override
  NotationData build() {
    final entry = ref.watch(selectedScoreProvider);
    if (entry != null) {
      Future.microtask(() => _load(entry));
    }
    return const NotationData();
  }

  bool _abandoned(CatalogEntry entry) {
    try {
      return ref.read(selectedScoreProvider) != entry;
    } catch (_) {
      return true;
    }
  }

  NotationEngine get _engine => ref.read(notationEngineProvider);

  Future<void> _load(CatalogEntry entry) async {
    final width = state.availableWidth > 0
        ? state.availableWidth
        : _initialWidth;
    try {
      final bytes = await ref
          .read(scoreAssetSourceProvider)
          .load(entry.assetPath);
      final document = await _engine.parse(bytes);
      if (_abandoned(entry)) return;
      final systems = _engine.layout(document, width);
      state = NotationData(
        document: document,
        systems: systems,
        availableWidth: width,
      );
    } catch (e) {
      if (_abandoned(entry)) return;
      debugPrint('Notation load failed for ${entry.id}: $e');
      state = NotationData(
        failure: ScoreLoadFailure.generic,
        availableWidth: width,
      );
    }
  }

  void setAvailableWidth(double width) {
    if (width <= 0) return;
    if ((width - state.availableWidth).abs() < _relayoutThreshold) return;
    final document = state.document;
    if (document == null) {
      state = state.copyWith(availableWidth: width);
      return;
    }
    state = state.copyWith(
      availableWidth: width,
      systems: _engine.layout(document, width),
    );
  }
}
