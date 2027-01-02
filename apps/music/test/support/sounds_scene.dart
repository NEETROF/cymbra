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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/services/plan_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/private_soundfont_service.dart';
import 'package:music/services/soundfont_catalog_service.dart';
import 'package:music/services/soundfont_importer.dart';
import 'package:music/services/soundfont_preview_service.dart';
import 'package:music/services/soundfont_source.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/imported_soundfonts.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/piano_catalog.dart';
import 'package:music/state/plan_notifier.dart';
import 'package:music/state/player_data.dart' show TimedNote;
import 'package:music/state/session_notifier.dart';
import 'package:music/state/sound_preview_sample.dart';
import 'package:music/state/sound_shelf.dart';

import 'fakes.dart';
import 'music_data_fakes.dart';
import 'prefs_fakes.dart';
import 'soundfont_fakes.dart';

/// The shop and the points of the player, in memory: [redeem] takes the points
/// and gives the sound, as the server does.
class FakeSoundShop implements CuratorRewardsService {
  FakeSoundShop({this.items = const [], this.points = 0});

  List<RewardShopItemView> items;

  /// Null when the server does not answer.
  int? points;
  bool failRedeem = false;

  /// The prices cannot be read.
  bool failList = false;
  final redeemed = <String>[];

  @override
  Future<List<RewardShopItemView>> listShop() async =>
      failList ? throw StateError('offline') : items;

  @override
  Future<CuratorRewardsView> getRewards() async => CuratorRewardsView(
    lifetimePoints: 0,
    spendableBalance: points ?? (throw StateError('offline')),
    level: 0,
    levelFloor: 0,
    nextLevelAt: 50,
    totalRatings: 0,
    coverageContribution: 0,
    alignmentRate: 0,
    badges: const [],
    recent: const [],
  );

  @override
  Future<RedeemResultView> redeem(String rewardKey) async {
    if (failRedeem) throw StateError('refused');
    redeemed.add(rewardKey);
    final item = items.firstWhere((i) => i.key == rewardKey);
    points = (points ?? 0) - item.pointCost;
    items = [
      for (final i in items) i.key == rewardKey ? i.copyWith(owned: true) : i,
    ];
    return RedeemResultView(owned: true, newBalance: points!);
  }
}

RewardShopItemView shopItem(
  String key,
  int cost, {
  String? label,
  bool owned = false,
  bool redeemable = true,
}) => RewardShopItemView(
  key: key,
  label: label ?? key,
  instrument: 'piano',
  license: 'CC0-1.0',
  attribution: '',
  pointCost: cost,
  redeemable: redeemable,
  owned: owned,
);

PianoEntry addedSound(
  String id,
  String label, {
  SoundFamily family = SoundFamily.keyboard,
}) => PianoEntry(
  id: id,
  label: label,
  kind: PianoKind.user,
  source: '/copied/$id.sf2',
  family: family,
  remoteId: 'remote-$id',
);

/// An example nobody hears: the real one needs the native library.
CardPreviewScore soundSample({
  List<TimedNote> notes = const [],
  double endMs = 0,
  bool percussion = false,
}) => CardPreviewScore(
  notes: notes,
  rests: const [],
  songEndMs: endMs,
  bpm: 120,
  keyFifths: 0,
  beats: 4,
  beatType: 4,
  measureStartMs: const [],
  startMs: 0,
  isPercussion: percussion,
);

class _FixedPlan extends Plan {
  _FixedPlan(this._plan);

  final PlanSnapshotView _plan;

  @override
  Future<PlanSnapshotView> build() async => _plan;
}

/// Everything the Sounds screen depends on, in memory.
class SoundsScene {
  SoundsScene({
    this.instrument = AppInstrument.keyboard,
    this.drums = true,
    this.catalogue = const [],
    this.added = const [],
    this.library = const [],
    this.models = const {},
    this.withClip = const {},
    this.brokenFonts = const {},
    this.plan = PlanSnapshotView.free,
    List<RewardShopItemView> shop = const [],
    int? points = 0,
    CardPreviewScore? sample,
    CardPreviewScore? kitSample,
  }) : shop = FakeSoundShop(items: shop, points: points),
       sample = sample ?? soundSample(),
       kitSample = kitSample ?? soundSample(percussion: true),
       private = FakePrivateSoundFontService(
         library: [
           for (final sound in added)
             if (!library.any((r) => r.id == sound.remoteId))
               RemoteSoundFont(
                 id: sound.remoteId!,
                 label: sound.label,
                 sizeBytes: 1,
               ),
           ...library,
         ],
       );

  /// The sounds of `Refonte-sons-*`.
  factory SoundsScene.drawnPianos({List<RemoteSoundFont> library = const []}) =>
      SoundsScene(
        points: 140,
        added: [
          addedSound('home', 'Piano de la maison'),
          for (final remote in library)
            addedSound(remote.id.replaceFirst('remote-', ''), remote.label),
        ],
        library: library,
        withClip: {'harpsichord', 'grand', 'electric', 'organ'},
        catalogue: [
          fakeDownloadPiano(id: 'felt', label: 'Felt', license: 'CC0-1.0'),
          fakeDownloadPiano(
            id: 'harpsichord',
            label: 'Harpsichord',
            license: 'CC0-1.0',
            contributorCredit: 'leo',
            hasPreview: true,
          ),
          fakeDownloadPiano(
            id: 'grand',
            label: 'Salamander',
            attribution: 'Alexander Holm',
            hasPreview: true,
          ),
          fakeDownloadPiano(
            id: 'electric',
            label: 'Piano électrique',
            license: 'CC0-1.0',
            hasPreview: true,
          ),
          fakeDownloadPiano(
            id: 'organ',
            label: 'Orgue de chapelle',
            license: 'CC0-1.0',
            hasPreview: true,
          ),
        ],
        shop: [
          shopItem('felt', 50, owned: true),
          shopItem('organ', 250),
          shopItem('harpsichord', 80, label: 'Clavecin'),
          shopItem('grand', 120),
          shopItem('electric', 200),
        ],
        models: {
          defaultPianoId: 'upright',
          'felt': 'felt',
          'harpsichord': 'harpsichord',
          'grand': 'grand',
          'electric': 'electric',
          'organ': 'organ',
        },
      );

  /// The same sounds for an account that has them all: `Refonte-sons-offerts-*`,
  /// `Refonte-batterie-sons-offerts-*`.
  SoundsScene allOpen() => SoundsScene(
    instrument: instrument,
    points: shop.points,
    added: added,
    withClip: withClip,
    catalogue: [
      for (final s in catalogue)
        s.id == 'felt' ? s.copyWith(label: 'Piano feutré') : s,
    ],
    shop: [
      for (final i in shop.items)
        i.copyWith(owned: true, pointCost: i.key == 'felt' ? 60 : i.pointCost),
    ],
    models: models,
    plan: const PlanSnapshotView(plan: 'premium'),
  );

  /// The sounds of `Refonte-batterie-sons-*`.
  factory SoundsScene.drawnKits() {
    PianoEntry kit(String id, String label, {String? by}) => fakeDownloadPiano(
      id: id,
      label: label,
      family: SoundFamily.percussion,
      license: 'CC0-1.0',
      contributorCredit: by,
      hasPreview: true,
    );
    return SoundsScene(
      instrument: AppInstrument.drums,
      points: 140,
      added: [addedSound('own', 'Ma batterie', family: SoundFamily.percussion)],
      withClip: {'rock', 'box', 'electronic', 'studio'},
      catalogue: [
        kit('jazz', 'Kit jazz'),
        kit('rock', 'Kit rock'),
        kit('box', 'Box', by: 'leo'),
        kit('electronic', 'Kit électronique'),
        kit('studio', 'Kit de studio'),
      ],
      shop: [
        shopItem('rock', 80),
        shopItem('box', 120),
        shopItem('electronic', 200),
        shopItem('studio', 250),
      ],
      models: {
        defaultKitId: 'standard',
        'jazz': 'jazz',
        'rock': 'rock',
        'box': 'drum_machine',
        'electronic': 'electronic',
        'studio': 'studio',
      },
    );
  }

  /// The sounds of `Refonte-sons-modeles-*`: those of the online catalogue, for
  /// an account that has them all, with the model the server names.
  factory SoundsScene.catalogue(
    AppInstrument instrument, {
    bool phone = false,
  }) {
    const wen = ('Frank Wen (Fluid R3)', 'MIT');
    const freePats = ('FreePats (Roberto)', 'CC0-1.0');
    const strix = ('Strix SoundFont Team / FreePats', 'CC0-1.0');
    final drums = instrument == AppInstrument.drums;
    final sounds = drums
        ? const [
            ('studio', 'Studio Kit', wen, 10),
            ('synthesizer', 'Synthesizer Kit', freePats, 10),
            ('brushes', 'Brush Kit', wen, 20),
            ('electronic', 'Electronic Kit', wen, 20),
            ('jazz', 'Jazz Kit', wen, 20),
            ('drum_machine', 'Drum Machine', wen, 20),
            ('power', 'Power Kit', wen, 20),
          ]
        : const [
            ('honky_tonk', 'Honky-Tonk Piano', wen, 10),
            ('clavinet', 'Clavinet', wen, 10),
            ('drawbar_organ', 'Drawbar Organ', freePats, 10),
            ('percussive_organ', 'Percussive Organ', strix, 10),
            ('soft_electric', 'Soft Electric Piano', wen, 20),
            ('eighties_electric', 'Electric Piano 80s', freePats, 20),
            ('rock_organ', 'Rock Organ', strix, 20),
          ];
    const onPhone = {
      'synthesizer',
      'brushes',
      'drum_machine',
      'power',
      'honky_tonk',
      'drawbar_organ',
      'eighties_electric',
      'rock_organ',
    };
    final shown = [
      for (final s in sounds)
        if (!phone || onPhone.contains(s.$1)) s,
    ];
    return SoundsScene(
      instrument: instrument,
      points: 140,
      plan: const PlanSnapshotView(plan: 'premium'),
      catalogue: [
        for (final (model, label, (author, licence), _) in shown)
          fakeDownloadPiano(
            id: 'id-$model',
            label: label,
            family: drums ? SoundFamily.percussion : SoundFamily.keyboard,
            license: licence,
            attribution: author,
            hasPreview: true,
            model: model,
          ),
      ],
      withClip: {for (final s in shown) 'id-${s.$1}'},
      shop: [
        for (final (model, _, _, cost) in shown)
          shopItem('id-$model', cost, owned: true),
      ],
    );
  }

  final AppInstrument instrument;

  /// Whether the drums are switched on.
  final bool drums;
  final List<PianoEntry> catalogue;
  final List<PianoEntry> added;
  final List<RemoteSoundFont> library;
  final Map<String, String> models;
  final Set<String> withClip;
  final Set<String> brokenFonts;
  final PlanSnapshotView plan;
  final FakeSoundShop shop;
  final CardPreviewScore sample;
  final CardPreviewScore kitSample;
  final FakePrivateSoundFontService private;

  final audio = RecordingAudioService();
  final importer = FakeSoundFontImporter();
  late final clips = FakeSoundFontPreviewService(available: withClip);
  late final fonts = FakeSoundFontSource(failIds: brokenFonts);
  late final prefs = FakePreferencesService({
    ImportedSoundFonts.prefsKey: jsonEncode([
      for (final s in added) s.toJson(),
    ]),
  });

  List<Override> get overrides => [
    connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
    musicDataServiceProvider.overrideWithValue(FakeMusicDataService()),
    preferencesServiceProvider.overrideWithValue(prefs),
    drumsEnabledProvider.overrideWithValue(drums),
    effectiveInstrumentContextProvider.overrideWithValue(instrument),
    soundFontImporterProvider.overrideWithValue(importer),
    privateSoundFontServiceProvider.overrideWithValue(private),

    currentUserIdProvider.overrideWithValue('u1'),
    planProvider.overrideWith(() => _FixedPlan(plan)),
    soundFontSourceProvider.overrideWithValue(fonts),
    soundFontPreviewServiceProvider.overrideWithValue(clips),
    curatorRewardsServiceProvider.overrideWithValue(shop),
    noDownloadedSounds,
    soundFontCatalogServiceProvider.overrideWithValue(
      FakeSoundFontCatalogService(downloadable: catalogue),
    ),
    audioServiceProvider.overrideWithValue(audio),
    soundPreviewSampleProvider.overrideWith((ref) async => sample),
    kitPreviewSampleProvider.overrideWith((ref) async => kitSample),
    if (models.isNotEmpty) soundModelKeysProvider.overrideWithValue(models),
  ];
}
