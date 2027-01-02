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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/area_rail.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/app_area.dart';
import '../state/drums_access.dart';
import '../state/instrument_context.dart';
import '../state/offline_copies.dart';
import '../state/session_notifier.dart';
import '../theme/redesign_theme.dart';
import '../widgets/midnight_listener.dart';
import 'community_screen.dart';
import 'home_screen.dart';
import 'learning_path_screen.dart';
import 'my_scores_screen.dart';
import 'open_area.dart';
import 'profile_screen.dart';
import 'score_hub_screen.dart';
import 'settings_screen.dart';
import 'soundfonts_screen.dart';

/// The app once the player is in: the rail, and the current area beside it
/// (change: restyle-music-app, `music-app-navigation`).
///
/// The areas have their own [Navigator], so a page opened from one of them
/// (help, licences…) keeps the rail; [pushFullScreen] covers it. The home stays
/// under the other areas, which are built when they open and dropped when left.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final _navigator = GlobalKey<NavigatorState>();

  Future<void> _open(AppArea area) async {
    if (!await mayEnterArea(context, ref, area) || !mounted) return;
    // Leave the pages opened from the current area: an entry of the rail always
    // shows the start of its area.
    _navigator.currentState?.popUntil((route) => route.settings is Page);
    ref.read(currentAreaProvider.notifier).select(area);
  }

  /// Beside the rail, over the area on screen.
  void _openSettings() {
    final areas = _navigator.currentState;
    if (areas == null) return;
    areas.popUntil((route) => route.settings is Page);
    openSettings(areas.context);
  }

  void _areaRemoved(Page<Object?> page) {
    // The system's back button closed the area on screen.
    if (page.key == ValueKey(ref.read(currentAreaProvider))) {
      ref.read(currentAreaProvider.notifier).select(AppArea.play);
    }
  }

  /// Behind the end of a piece, where the player chose to go next.
  void _goAfterPiece(AfterPiece where) {
    final areas = _navigator.currentState;
    if (areas == null) return;
    areas.popUntil((route) => route.settings is Page);
    if (where == AfterPiece.catalogue) {
      browseCatalogue(context, ref, mine: false);
      return;
    }
    ref.read(currentAreaProvider.notifier).select(AppArea.play);
    if (where == AfterPiece.scores) {
      // Over the home, once it is the area on screen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (areas.mounted) openMyScores(areas.context);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(nextAfterPieceProvider, (_, where) {
      if (where == null) return;
      ref.read(nextAfterPieceProvider.notifier).clear();
      _goAfterPiece(where);
    });
    // Works on its own, as long as the app is open.
    ref.listen(offlineCopiesProvider, (_, _) {});
    final area = ref.watch(currentAreaProvider);
    if (ref.watch(wantedAreaProvider) == area &&
        ref.watch(canUseOnlineServicesProvider)) {
      // Reached: the next shell opens on Play again.
      final wanted = ref.read(wantedAreaProvider.notifier);
      WidgetsBinding.instance.addPostFrameCallback((_) => wanted.forget());
    }
    return MidnightListener(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RedesignTheme(
            child: _Rail(
              current: area,
              onOpen: (area) => unawaited(_open(area)),
              onSettings: _openSettings,
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              child: ClipRect(
                child: NavigatorPopHandler(
                  onPopWithResult: (_) => _navigator.currentState?.maybePop(),
                  child: Navigator(
                    key: _navigator,
                    pages: [
                      const _AreaPage(AppArea.play),
                      if (area != AppArea.play) _AreaPage(area),
                    ],
                    onDidRemovePage: _areaRemoved,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Rail extends ConsumerWidget {
  const _Rail({
    required this.current,
    required this.onOpen,
    required this.onSettings,
  });

  final AppArea current;
  final ValueChanged<AppArea> onOpen;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final signedIn = ref.watch(canUseOnlineServicesProvider);

    RailEntry entry(AppArea area, IconData icon, String label) => RailEntry(
      key: Key('rail-${area.name}'),
      icon: icon,
      label: label,
      current: area == current,
      onTap: () => onOpen(area),
    );

    return AreaRail(
      entries: [
        entry(AppArea.play, Icons.play_arrow, l10n.navPlay),
        if (ref.watch(pathVisibleProvider))
          entry(AppArea.path, Icons.menu_book, l10n.navPath),
        entry(AppArea.catalogue, Icons.search, l10n.navCatalogue),
        entry(AppArea.community, Icons.groups, l10n.communityTitle),
        entry(AppArea.sounds, Icons.graphic_eq, l10n.navSounds),
      ],
      instruments: ref.watch(drumsEnabledProvider)
          ? _instruments(ref, l10n)
          : null,
      account: signedIn
          ? entry(AppArea.profile, Icons.person, l10n.accountProfile)
          : entry(AppArea.profile, Icons.login, l10n.signIn),
      settings: RailEntry(
        key: const Key('rail-settings'),
        icon: Icons.settings,
        label: l10n.settingsTitle,
        onTap: onSettings,
      ),
    );
  }

  RailInstruments _instruments(WidgetRef ref, AppLocalizations l10n) {
    final instrument = ref.watch(effectiveInstrumentContextProvider);
    String nameOf(AppInstrument value) => switch (value) {
      AppInstrument.keyboard => l10n.instrumentKeyboard,
      AppInstrument.drums => l10n.instrumentDrums,
    };
    return RailInstruments(
      semanticLabel: l10n.navInstrument(nameOf(instrument)),
      entries: [
        for (final value in AppInstrument.values)
          RailEntry(
            key: const Key('rail-instrument'),
            icon: switch (value) {
              AppInstrument.keyboard => Icons.piano,
              AppInstrument.drums => Icons.album_outlined,
            },
            label: nameOf(value),
            current: value == instrument,
            onTap: () =>
                ref.read(instrumentContextProvider.notifier).select(value),
          ),
      ],
    );
  }
}

class _AreaPage extends Page<void> {
  const _AreaPage(this.area);

  final AppArea area;

  @override
  LocalKey get key => ValueKey(area);

  @override
  Route<void> createRoute(BuildContext context) => _AreaRoute(this);
}

/// Shows an area at once, without the back arrow its screen's bar would add:
/// one leaves an area by the rail. The profile of a phone, absent from the
/// rail, brings its own arrow.
class _AreaRoute extends PageRouteBuilder<void> {
  _AreaRoute(_AreaPage page)
    : super(
        settings: page,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => switch (page.area) {
          AppArea.play => const HomeScreen(),
          AppArea.path => const LearningPathScreen(),
          AppArea.catalogue => const ScoreHubScreen(),
          AppArea.community => const CommunityScreen(),
          AppArea.sounds => const SoundFontsScreen(),
          AppArea.profile => const ProfileScreen(),
        },
      );

  @override
  bool get impliesAppBarDismissal => false;
}
