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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../painters/sound_picture_painter.dart' show SoundModel;
import 'curator_profile_notifier.dart';
import 'drums_access.dart';
import 'imported_soundfonts.dart';
import 'instrument_context.dart';
import 'piano_catalog.dart';
import 'plan_notifier.dart';
import 'reward_shop_notifier.dart';
import 'selected_kit.dart';
import 'selected_piano.dart';

part 'sound_shelf.freezed.dart';
part 'sound_shelf.g.dart';

/// One sound as the Sounds screen shows it (change: restyle-music-app).
@freezed
abstract class ShelfSound with _$ShelfSound {
  const ShelfSound._();

  const factory ShelfSound({
    required PianoEntry entry,

    /// What it looks like.
    required SoundModel model,

    /// Whether it goes by the name of its model, rather than by its own.
    @Default(false) bool namedByModel,

    /// Points it costs, while the player has not unlocked it.
    int? price,

    /// Points it costs, when the player has it without paying: shown crossed out.
    int? waivedPrice,

    /// Whether the player paid for it with points.
    @Default(false) bool unlocked,
    @Default(false) bool selected,

    /// False for a kit the player added, while the drums are switched off: it
    /// can only be managed.
    @Default(true) bool usable,
  }) = _ShelfSound;

  String get id => entry.id;
  bool get locked => price != null;
  bool get added => entry.kind == PianoKind.user;
}

/// The sounds of the instrument in use.
@freezed
abstract class SoundShelf with _$SoundShelf {
  const factory SoundShelf({
    required SoundFamily family,

    /// The one the player plays with.
    required ShelfSound current,

    /// Those the player can choose, [current] included.
    required List<ShelfSound> mine,

    /// Those that cost points, the cheapest first.
    required List<ShelfSound> toUnlock,
  }) = _SoundShelf;
}

/// The instrument whose sounds are shown.
@riverpod
SoundFamily shelfFamily(Ref ref) =>
    switch (ref.watch(effectiveInstrumentContextProvider)) {
      AppInstrument.keyboard => SoundFamily.keyboard,
      AppInstrument.drums => SoundFamily.percussion,
    };

/// The model of each catalogue sound that has one, by id.
///
/// The app knows the two it ships with; the server names the others (change:
/// add-music-sound-models). One without a model shows the default picture under
/// its own name, and nothing is guessed from it.
@riverpod
Map<String, String> soundModelKeys(Ref ref) => {
  for (final entry in ref.watch(pianoCatalogProvider)) entry.id: ?entry.model,
  defaultPianoId: SoundModel.upright.key,
  defaultKitId: SoundModel.standardKit.key,
};

@riverpod
SoundShelf soundShelf(Ref ref) {
  final family = ref.watch(shelfFamilyProvider);
  final keys = ref.watch(soundModelKeysProvider);
  final shop = ref.watch(rewardShopItemsByKeyProvider);
  final hidden = ref.watch(hiddenSoundIdsProvider);
  final selectedId = switch (family) {
    SoundFamily.keyboard => ref.watch(selectedPianoProvider),
    SoundFamily.percussion => ref.watch(selectedKitProvider),
  };

  // A paid plan opens every sound; the server does not tell which were also paid
  // for with points.
  final paidPlan =
      ref.watch(planProvider.select((p) => p.valueOrNull?.plan ?? 'free')) !=
      'free';

  // Without the drums there is no other place to rename or delete an added kit.
  final showKits =
      family == SoundFamily.keyboard && !ref.watch(drumsEnabledProvider);

  final sounds = <ShelfSound>[];
  for (final entry in ref.watch(pianoCatalogProvider)) {
    final added = entry.kind == PianoKind.user;
    final usable = entry.family == family;
    if (!usable && !(showKits && added)) continue;
    if (hidden.contains(entry.id)) continue;
    final named = added ? null : SoundModel.fromKey(keys[entry.id], family);
    final item = added ? null : shop[entry.id];
    final costs = item != null && item.pointCost > 0;
    sounds.add(
      ShelfSound(
        entry: entry,
        model:
            named ??
            (added
                ? SoundModel.addedOf(entry.family)
                : SoundModel.defaultOf(family)),
        namedByModel: named != null,
        price: costs && !item.owned ? item.pointCost : null,
        waivedPrice: costs && item.owned && paidPlan ? item.pointCost : null,
        unlocked: costs && item.owned && !paidPlan,
        selected: entry.id == selectedId,
        usable: usable,
      ),
    );
  }

  // Two sounds of the same model would read the same: both keep their own name.
  final uses = <SoundModel, int>{};
  for (final sound in sounds.where((s) => s.namedByModel)) {
    uses.update(sound.model, (n) => n + 1, ifAbsent: () => 1);
  }
  final named = [
    for (final sound in sounds)
      sound.copyWith(
        namedByModel: sound.namedByModel && uses[sound.model] == 1,
      ),
  ];

  final open = named.where((s) => !s.locked).toList();
  final mine = [
    ...open.where((s) => s.waivedPrice == null && !s.added),
    ...open.where((s) => s.waivedPrice != null).toList()
      ..sort((a, b) => a.waivedPrice!.compareTo(b.waivedPrice!)),
    ...open.where((s) => s.added),
  ];
  return SoundShelf(
    family: family,
    current: mine.firstWhere(
      (s) => s.selected,
      orElse: () => mine.firstWhere((s) => s.usable),
    ),
    mine: mine,
    toUnlock: named.where((s) => s.locked).toList()
      ..sort((a, b) => a.price!.compareTo(b.price!)),
  );
}

/// The sounds the player proposed to everyone, whatever the answer.
@riverpod
List<PianoEntry> proposedSounds(Ref ref) => [
  for (final entry
      in ref.watch(importedSoundFontsProvider).valueOrNull ??
          const <PianoEntry>[])
    if (entry.proposalStatus != null) entry,
];

/// Points the player can spend, or null while they are not known (signed out,
/// offline).
@riverpod
int? spendablePoints(Ref ref) => ref.watch(
  curatorProfileProvider.select((p) => p.valueOrNull?.spendableBalance),
);
