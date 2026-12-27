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

import '../components/announcement_dialog.dart';
import '../components/badge_seal.dart';
import '../components/hero_figure.dart';
import '../components/panel.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/badges_screen.dart';
import '../screens/points_screen.dart';
import '../state/performance_scoring.dart';
import '../state/player_notifier.dart';
import '../state/run_announcements.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/redesign_theme.dart';

/// Announces over the player what playing just brought: a badge, or a level
/// (change: add-play-rewards).
///
/// After a scored run the end-of-piece screen does it instead, once the score
/// has been seen. A session on a few measures has no such screen. Nothing comes
/// over a piece that plays or counts down: it waits for the next pause.
class PlayRewardListeners extends ConsumerWidget {
  const PlayRewardListeners({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AnnouncementPresenter(
    ready:
        ref.watch(
          performanceScorerProvider.select((s) => s.lastResult == null),
        ) &&
        // The countdown is part of playing, and the next note starts an armed
        // piece.
        !ref.watch(playerProvider.select((s) => s.isPlaying || s.armed)),
    child: child,
  );
}

/// Shows the pending announcements one at a time over [child], while [ready]
/// and while no other page covers it.
class AnnouncementPresenter extends ConsumerStatefulWidget {
  const AnnouncementPresenter({
    super.key,
    required this.ready,
    required this.child,
  });

  final bool ready;
  final Widget child;

  @override
  ConsumerState<AnnouncementPresenter> createState() =>
      _AnnouncementPresenterState();
}

class _AnnouncementPresenterState extends ConsumerState<AnnouncementPresenter> {
  bool _showing = false;

  /// Also when the page is on top again (see [build]).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _next();
  }

  @override
  void didUpdateWidget(AnnouncementPresenter oldWidget) {
    super.didUpdateWidget(oldWidget);
    _next();
  }

  void _next() {
    if (_showing || !widget.ready) return;
    // After the frame: the page may be closing at this very moment.
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_show()));
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _show() async {
    if (!mounted || _showing || !widget.ready) return;
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return;
    final pending = ref.read(runAnnouncementsProvider);
    if (pending.isEmpty) return;
    _showing = true;
    final announcement = pending.first;
    await showAnnouncement(context, announcement);
    _showing = false;
    if (!mounted) return;
    ref.read(runAnnouncementsProvider.notifier).done(announcement);
    _next();
  }

  @override
  Widget build(BuildContext context) {
    ModalRoute.isCurrentOf(context);
    ref.listen(runAnnouncementsProvider, (_, _) => _next());
    return widget.child;
  }
}

/// The window of one [announcement].
Future<void> showAnnouncement(
  BuildContext context,
  RunAnnouncement announcement,
) => showDialog<void>(
  context: context,
  builder: (_) =>
      RedesignTheme(child: _AnnouncementWindow(announcement: announcement)),
);

class _AnnouncementWindow extends StatelessWidget {
  const _AnnouncementWindow({required this.announcement});

  final RunAnnouncement announcement;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final (key, picture, lead, title, text, see, page) = switch (announcement) {
      BadgeAnnouncement(:final badge, :final next) => (
        'badge-announcement',
        BadgeSeal(
          badgeId: badge.isTracked ? badge.track : badge.key,
          size: compact ? 150 : 196,
        ),
        l10n.announceBadge,
        badge.labelIn(language),
        [
          badge.descriptionIn(language),
          if (next != null) l10n.announceNextTier(next.threshold),
        ].join(' '),
        l10n.announceSeeBadges,
        const BadgesScreen() as Widget,
      ),
      LevelAnnouncement(:final level, :final points) => (
        'level-announcement',
        HeroFigure(
          text: '$level',
          size: compact ? 170 : 230,
          color: tokens.accent,
        ),
        l10n.announceLevel,
        l10n.announceLevelName(level),
        l10n.announceLevelText(points),
        l10n.announceSeePoints,
        const PointsScreen(),
      ),
    };
    return AnnouncementDialog(
      key: Key(key),
      picture: ExcludeSemantics(child: picture),
      lead: lead,
      title: title,
      text: text,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(
            context,
          ).pushReplacement(MaterialPageRoute<void>(builder: (_) => page)),
          child: Text(see),
        ),
        WideButton(
          width: context.metrics.compact ? 136 : 210,
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.announceContinue),
          ),
        ),
      ],
    );
  }
}
