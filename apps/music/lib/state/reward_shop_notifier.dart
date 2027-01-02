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
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import '../services/curator_rewards_service.dart';
import '../services/plan_service.dart';
import '../services/soundfont_storage.dart';
import 'curator_profile_notifier.dart';
import 'music_data_epoch.dart';
import 'owned_sounds_store.dart';
import 'piano_catalog.dart';
import 'plan_notifier.dart';
import 'session_notifier.dart';

part 'reward_shop_notifier.freezed.dart';
part 'reward_shop_notifier.g.dart';

/// Immutable state of the reward shop (change: add-curation-rewards): the loaded
/// items, plus a transient "just redeemed" cue so a dedicated listener can show a
/// celebration exactly once per redeem.
@freezed
abstract class RewardShopState with _$RewardShopState {
  const factory RewardShopState({
    required List<RewardShopItemView> items,

    /// The account these items were read for.
    String? userId,

    /// The label of the reward just redeemed (for the celebration), or null.
    String? lastRedeemedLabel,

    /// Increments once per completed redeem so a listener fires even for two
    /// consecutive redeems (or a redeem after a prior one with the same label).
    @Default(0) int redeemSeq,
    @Default(false) bool redeemError,
  }) = _RewardShopState;
}

/// Drives the reward shop: lists items through the injectable
/// [curatorRewardsServiceProvider] and owns the redeem mutation. On a successful
/// redeem it reloads its own items and bumps [rewardRevisionProvider] so the
/// curator profile (balance) refreshes reactively — the shop never invalidates a
/// sibling (architecture rule 2).
@riverpod
class RewardShop extends _$RewardShop {
  @override
  Future<RewardShopState> build() async {
    ref.watch(musicDataEpochProvider);
    // Prices are only told to an account: read again when one signs in.
    final userId = ref.watch(currentUserIdProvider);
    // The server answers ownership per account (a plan still running owns the whole
    // shop): re-read when the plan changes. Reading the value, not the AsyncValue,
    // keeps a loading→data transition of the same plan from churning the shop.
    ref.watch(
      planProvider.select((p) => (p.valueOrNull ?? PlanSnapshotView.free).plan),
    );
    final connectivity = ref.watch(connectivityServiceProvider);
    StreamSubscription<void>? retry;
    var disposed = false;
    ref.onDispose(() {
      disposed = true;
      retry?.cancel();
    });
    try {
      return RewardShopState(items: await _list(), userId: userId);
    } catch (_) {
      // Without prices the sounds stay hidden: ask again when the network returns.
      if (!disposed) {
        retry = connectivity.onOnline.listen((_) => ref.invalidateSelf());
      }
      rethrow;
    }
  }

  /// The shop as the server lists it. A costed sound this account once had, and
  /// that is still on this device, stays usable after a plan ends (change:
  /// make-music-free): it counts as owned here. The file alone is not enough:
  /// another account of this device may have downloaded it.
  Future<List<RewardShopItemView>> _list() async {
    final userId = ref.read(currentUserIdProvider);
    final store = ref.read(ownedSoundsStoreProvider);
    final storage = ref.read(soundFontStorageDirProvider.future);
    final items = await ref.read(curatorRewardsServiceProvider).listShop();
    if (userId != null) {
      await store.add(userId, {
        for (final i in items)
          if (i.pointCost > 0 && i.owned) i.key,
      });
    }
    if (!items.any((i) => i.pointCost > 0 && !i.owned)) return items;
    try {
      final had = await store.read(userId);
      final dir = await storage;
      return [
        for (final i in items)
          if (!i.owned &&
              had.contains(i.key) &&
              File('${dir.path}/${i.key}.sf2').existsSync())
            i.copyWith(owned: true)
          else
            i,
      ];
    } catch (e) {
      debugPrint('downloaded sounds could not be listed: $e');
      return items;
    }
  }

  /// Redeem the reward keyed by [rewardKey]. Fire-and-observe: the UI reacts to
  /// the resulting state (loaded items refresh; a `lastRedeemedLabel`/`redeemSeq`
  /// cue drives the celebration; `redeemError` drives the error snackbar). A
  /// failure lands in the state, never thrown.
  Future<void> redeem(String rewardKey) async {
    final prev = state.valueOrNull;
    final userId = ref.read(currentUserIdProvider);
    final label = prev?.items
        .where((i) => i.key == rewardKey)
        .map((i) => i.label)
        .firstOrNull;
    state = await AsyncValue.guard(() async {
      try {
        await ref.read(curatorRewardsServiceProvider).redeem(rewardKey);
      } catch (_) {
        // Reload so the shop reflects the (unchanged) server truth, and surface
        // the failure through the state (never a raw exception to the UI).
        final items = await _list();
        return RewardShopState(
          items: items,
          userId: userId,
          redeemError: true,
          redeemSeq: (prev?.redeemSeq ?? 0) + 1,
        );
      }
      // Persisted: signal the profile (balance) to refresh reactively.
      ref.read(rewardRevisionProvider.notifier).bump();
      final items = await _list();
      return RewardShopState(
        items: items,
        userId: userId,
        lastRedeemedLabel: label,
        redeemSeq: (prev?.redeemSeq ?? 0) + 1,
      );
    });
  }
}

/// The reward-shop items keyed by their `key`, for cross-referencing SoundFont
/// catalog entries (a piano `id` == a shop item `key`). Empty while loading / on
/// error, so callers just treat an absent key as "not a costed reward".
@riverpod
Map<String, RewardShopItemView> rewardShopItemsByKey(Ref ref) {
  final items = _shopOfAccount(ref)?.items ?? const [];
  return {for (final i in items) i.key: i};
}

/// The shop, unless it was read for another account: a provider keeps its last
/// value while it reads again, and when that fails.
RewardShopState? _shopOfAccount(Ref ref) {
  final shop = ref.watch(rewardShopProvider).valueOrNull;
  return shop?.userId == ref.watch(currentUserIdProvider) ? shop : null;
}

/// The catalogue sounds this account had, and that are on this device, by id.
@riverpod
Future<Set<String>> downloadedSoundIds(Ref ref) async {
  final sounds = ref.watch(pianoCatalogProvider);
  // Nobody signed in: no account whose sounds these would be.
  if (!ref.watch(canUseOnlineServicesProvider)) return const {};
  final userId = ref.watch(currentUserIdProvider);
  final storage = ref.watch(soundFontStorageDirProvider.future);
  final had = await ref.watch(ownedSoundsStoreProvider).read(userId);
  final dir = await storage;
  return {
    for (final s in sounds)
      if (s.kind == PianoKind.download &&
          had.contains(s.id) &&
          File('${dir.path}/${s.source}.sf2').existsSync())
        s.id,
  };
}

/// The sounds the lists leave out rather than show wrongly:
/// - those nobody can obtain (change: make-music-free): costed, not owned, and
///   not redeemable with points;
/// - while the prices are unknown, every catalogue sound that is not on this
///   device from this account: a costed one would look free.
@riverpod
Set<String> hiddenSoundIds(Ref ref) {
  final shop = _shopOfAccount(ref);
  if (shop == null) {
    final here =
        ref.watch(downloadedSoundIdsProvider).valueOrNull ?? const <String>{};
    return {
      for (final s in ref.watch(pianoCatalogProvider))
        if (s.kind == PianoKind.download && !here.contains(s.id)) s.id,
    };
  }
  return {
    for (final i in shop.items)
      if (i.pointCost > 0 && !i.owned && !i.redeemable) i.key,
  };
}
