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
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/short_message.dart';
import '../components/action_menu.dart';
import '../components/points.dart';
import '../components/sound_card.dart';
import '../components/sound_hero.dart';
import '../l10n/gen/app_localizations.dart';
import '../painters/kit_stage_painter.dart' show StagePiece;
import '../painters/sound_picture_painter.dart';
import '../services/content_report_service.dart' show ReportTarget;
import '../services/soundfont_catalog_service.dart'
    show serverSoundFontsProvider;
import '../state/imported_soundfonts.dart';
import '../state/piano_catalog.dart';
import '../state/reward_shop_notifier.dart';
import '../state/session_notifier.dart';
import '../state/session_state.dart';
import '../state/sound_audition.dart';
import '../state/sound_library.dart';
import '../state/sound_shelf.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/app_snackbar.dart' show showAppToast;
import '../widgets/report_content_sheet.dart';
import '../widgets/reward_celebration.dart';
import 'points_screen.dart';
import 'sound_windows.dart';

/// The Sounds area: the sound the player plays with, to try under their
/// fingers, those they can choose and those they can unlock, for the
/// instrument in use (change: restyle-music-app).
///
/// Drawings: `Refonte-sons-*`, `Refonte-batterie-sons-*`; the windows are in
/// `sound_windows.dart`.
class SoundFontsScreen extends ConsumerStatefulWidget {
  const SoundFontsScreen({super.key});

  @override
  ConsumerState<SoundFontsScreen> createState() => _SoundFontsScreenState();
}

class _SoundFontsScreenState extends ConsumerState<SoundFontsScreen> {
  @override
  void initState() {
    super.initState();
    // What the server knows may have changed since: a new sound, an answer of
    // the moderators.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(serverSoundFontsProvider);
      // Prices that could not be read are asked for again.
      if (ref.read(rewardShopProvider).hasError) {
        ref.invalidate(rewardShopProvider);
      }
      unawaited(ref.read(importedSoundFontsProvider.notifier).refresh());
    });
  }

  @override
  Widget build(BuildContext context) => const RedesignTheme(
    child: Scaffold(body: _SoundsListener(child: _SoundsPage())),
  );
}

/// Says what happened, and opens the window of a file once it is picked.
class _SoundsListener extends ConsumerStatefulWidget {
  const _SoundsListener({required this.child});

  final Widget child;

  @override
  ConsumerState<_SoundsListener> createState() => _SoundsListenerState();
}

class _SoundsListenerState extends ConsumerState<_SoundsListener> {
  @override
  void initState() {
    super.initState();
    // A large file may have been read after the player left the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ref.read(soundLibraryProvider).pick == null) return;
      // Not under a window that is already open.
      if (ModalRoute.of(context)?.isCurrent ?? true) _openPicked();
    });
  }

  void _openPicked() {
    final library = ref.read(soundLibraryProvider.notifier);
    unawaited(
      showSoundWindow(
        context,
        const AddSoundWindow(),
      ).whenComplete(library.dropFile),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void say(String message) => showShortMessage(context, message);
    void sayFailed(String message) =>
        showShortMessage(context, message, failed: true);

    ref
      ..listen(rewardShopProvider, (previous, next) {
        final state = next.valueOrNull;
        final before = previous?.valueOrNull;
        if (state == null ||
            before == null ||
            state.redeemSeq == before.redeemSeq) {
          return;
        }
        if (state.redeemError) return sayFailed(l10n.rewardShopRedeemError);
        final label = state.lastRedeemedLabel;
        if (label == null) return;
        unawaited(
          showRewardCelebration(
            context,
            title: l10n.rewardCelebrationRedeemedTitle,
            message: l10n.rewardShopRedeemed(label),
            icon: Icons.music_note,
          ),
        );
      })
      ..listen(soundAuditionProvider, (previous, next) {
        if (next.cueSeq == previous?.cueSeq) return;
        sayFailed(switch (next.cue) {
          SoundAuditionCue.noExample => l10n.soundfontsPreviewUnavailable,
          _ => l10n.soundfontsPreviewError,
        });
      })
      ..listen(soundLibraryProvider, (previous, next) {
        if (previous?.pick == null && next.pick != null) _openPicked();
        if (next.cueSeq == previous?.cueSeq) return;
        switch (next.cue) {
          case SoundLibraryCue.addFailed:
            sayFailed(l10n.soundsAddFailed);
          case SoundLibraryCue.addedToDrums:
            say(l10n.soundsAddedToDrums);
          case SoundLibraryCue.addedToPiano:
            say(l10n.soundsAddedToPiano);
          case SoundLibraryCue.proposed:
            say(l10n.proposeDone);
          case SoundLibraryCue.alreadyProposed:
            say(l10n.proposeAlreadyDone);
          case _:
            sayFailed(l10n.proposeError);
        }
      });
    return widget.child;
  }
}

/// The height is shared between the rows of cards, as in the drawings; the page
/// only scrolls when they would become too small.
class _SoundsPage extends StatelessWidget {
  const _SoundsPage();

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final safe = MediaQuery.paddingOf(context);
    final tall = MediaQuery.sizeOf(context).height > 960;
    final insets = compact
        ? EdgeInsets.fromLTRB(
            safe.left + 16,
            math.max(12, safe.top),
            math.max(16, safe.right + 8),
            math.max(14, safe.bottom),
          )
        : EdgeInsets.fromLTRB(
            safe.left + (tall ? 28 : 32),
            safe.top + (tall ? 18 : 26),
            safe.right + (tall ? 24 : 32),
            tall ? 32 : 28,
          );
    final header = compact ? 50.0 : 60.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final below =
            constraints.maxHeight -
            insets.vertical -
            header -
            SoundHero.heightOf(context);
        return SingleChildScrollView(
          padding: EdgeInsets.only(top: insets.top, bottom: insets.bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: insets.left,
                  right: insets.right,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: header),
                  child: const _Header(),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: insets.left,
                  right: insets.right,
                ),
                child: const _Hero(),
              ),
              if (compact)
                _CardLine(insets: insets, height: below)
              else
                Padding(
                  padding: EdgeInsets.only(
                    left: insets.left,
                    right: insets.right,
                  ),
                  child: _CardGrid(
                    height: below,
                    headingHeight: tall ? 60 : 52,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final points = ref.watch(spendablePointsProvider);
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 6 : 15),
      child: Row(
        children: [
          if (ModalRoute.of(context)?.impliesAppBarDismissal ?? false)
            const BackButton(),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                l10n.soundsTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.title(
                  compact ? TitleSize.s22 : TitleSize.s32,
                ),
              ),
            ),
          ),
          if (compact)
            TitleAction(
              key: const Key('sounds-add'),
              label: l10n.soundsAdd,
              icon: Icons.add_rounded,
              onPressed: () => _pickFile(ref),
            ),
          if (points != null) ...[
            const SizedBox(width: Gaps.lg),
            PointsPill(label: l10n.soundsPoints(points)),
          ],
        ],
      ),
    );
  }
}

void _pickFile(WidgetRef ref) =>
    unawaited(ref.read(soundLibraryProvider.notifier).pickFile());

class _Hero extends ConsumerWidget {
  const _Hero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final sound = ref.watch(soundShelfProvider.select((s) => s.current));
    final playing = ref.watch(
      soundAuditionProvider.select((s) => s.playingId == sound.id),
    );
    final audition = ref.read(soundAuditionProvider.notifier);
    final keyboard = sound.entry.family == SoundFamily.keyboard;
    return SoundHero(
      caption: l10n.soundsPlayingWith,
      name: soundName(l10n, sound),
      detail: soundDetail(l10n, sound),
      listenLabel: playing ? l10n.soundfontsStop : l10n.soundfontsPlay,
      playing: playing,
      onListen: () => audition.toggle(sound),
      hint: keyboard ? l10n.soundsTryKeyboard : l10n.soundsTryKit,
      stage: Consumer(
        builder: (context, ref, _) {
          // An example of another sound does not move the keys of this one.
          final sounding = ref.watch(
            soundAuditionProvider.select(
              (s) => s.playingId == null || s.playingId == sound.id
                  ? s.sounding
                  : const <int>{},
            ),
          );
          return keyboard
              ? KeyboardStage(
                  model: sound.model,
                  label: l10n.soundsKeyboardLabel,
                  sounding: sounding,
                  onPress: audition.press,
                  onRelease: audition.release,
                )
              : KitStage(
                  names: {
                    StagePiece.hiHat: l10n.kitPieceHiHat,
                    StagePiece.crash: l10n.kitPieceCrash,
                    StagePiece.kick: l10n.kitPieceKick,
                    StagePiece.snare: l10n.kitPieceSnare,
                  },
                  hitLabel: l10n.soundsHitPiece,
                  sounding: sounding,
                  onPress: audition.press,
                  onRelease: audition.release,
                );
        },
      ),
    );
  }
}

/// The cards of a phone: one line that runs off the screen.
class _CardLine extends ConsumerWidget {
  const _CardLine({required this.insets, required this.height});

  final EdgeInsets insets;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final shelf = ref.watch(soundShelfProvider);
    final headingHeight = 34 * soundTextScale(context);
    final cardHeight = math.max(
      height - headingHeight,
      80 + soundCardBody(context),
    );
    Widget section(String title, List<ShelfSound> sounds) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(title, height: headingHeight),
        Row(
          spacing: 10,
          children: [
            for (final sound in sounds)
              SizedBox(
                width: 164 * soundTextScale(context),
                height: cardHeight,
                child: _Card(sound),
              ),
          ],
        ),
      ],
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: EdgeInsets.only(left: insets.left, right: insets.right),
      child: Row(
        spacing: 20,
        children: [
          section(l10n.soundsMine, shelf.mine),
          if (shelf.toUnlock.isNotEmpty)
            section(l10n.soundsToUnlock, shelf.toUnlock),
        ],
      ),
    );
  }
}

/// The cards elsewhere: up to four in a row, one section under the other.
class _CardGrid extends ConsumerWidget {
  const _CardGrid({required this.height, required this.headingHeight});

  static const _gap = 20.0;

  final double height;
  final double headingHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final shelf = ref.watch(soundShelfProvider);
    final heading = headingHeight * soundTextScale(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = math.min<int>(
          4,
          math.max<int>(2, (width + _gap) ~/ (220 + _gap)),
        );
        final cardWidth = (width - (columns - 1) * _gap) / columns;
        // Two rows fill the page, whether or not a heading stands between them.
        final oneSection =
            shelf.toUnlock.isEmpty && shelf.mine.length + 1 > columns;
        final cardHeight = math.max(
          oneSection ? (height - heading - _gap) / 2 : height / 2 - heading,
          90 + soundCardBody(context),
        );
        Widget cards(List<Widget> children) => Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final child in children)
              // Rounded down, so that a row never drops its last card.
              SizedBox(
                width: cardWidth - .01,
                height: cardHeight,
                child: child,
              ),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Heading(l10n.soundsMine, height: heading),
            cards([
              for (final sound in shelf.mine) _Card(sound),
              AddSoundTile(
                key: const Key('sounds-add'),
                label: l10n.soundsAdd,
                detail: l10n.soundsAddDetail,
                onPressed: () => _pickFile(ref),
              ),
            ]),
            if (shelf.toUnlock.isNotEmpty) ...[
              _Heading(
                l10n.soundsToUnlock,
                height: heading,
                trailing: TitleAction(
                  label: l10n.soundsEarnPoints,
                  icon: Icons.chevron_right,
                  iconAfter: true,
                  onPressed: () {
                    ref.read(soundAuditionProvider.notifier).stop();
                    unawaited(
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PointsScreen(),
                        ),
                      ),
                    );
                  },
                ),
              ),
              cards([for (final sound in shelf.toUnlock) _Card(sound)]),
            ],
          ],
        );
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {required this.height, this.trailing});

  final String title;
  final double height;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final text = Semantics(
      header: true,
      child: Text(
        title,
        style: context.type.title(
          compact
              ? TitleSize.s16
              : (height >= 60 ? TitleSize.s24 : TitleSize.s22),
          weight: FontWeight.w700,
        ),
      ),
    );
    return Container(
      height: height,
      padding: EdgeInsets.only(top: compact ? 2 : 8),
      alignment: Alignment.centerLeft,
      child: trailing == null
          ? text
          : Row(
              children: [
                Expanded(child: text),
                trailing!,
              ],
            ),
    );
  }
}

class _Card extends ConsumerWidget {
  const _Card(this.sound);

  final ShelfSound sound;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final audition = ref.watch(soundAuditionProvider.select(_playback));
    final audible = canListenTo(sound, ref.read(soundAuditionProvider));
    final name = soundName(l10n, sound);
    final card = SoundCard(
      key: ValueKey('sound-${sound.id}'),
      picture: soundPicturePainter(sound.model, octaves: compact ? 1 : 2),
      name: name,
      detail: soundDetail(l10n, sound, short: compact),
      price: switch (sound.waivedPrice) {
        final points? => WaivedPrice(
          label: l10n.soundsPoints(points),
          semanticLabel: l10n.soundsPointsWaived(points),
        ),
        null => null,
      },
      selected: sound.selected,
      onLongPress: sound.locked ? () => _report(context, ref) : null,
      listen: SoundListenButton(
        label: !audible
            ? l10n.soundfontsPreviewUnavailable
            : (audition.playingId == sound.id
                  ? l10n.soundfontsStop
                  : l10n.soundsListenTo(name)),
        playing: audition.playingId == sound.id,
        onPressed: audible
            ? () => ref.read(soundAuditionProvider.notifier).toggle(sound)
            : null,
      ),
      footer: sound.locked
          ? _price(context, ref, l10n, name)
          : SoundChoice(
              selected: sound.selected,
              label: switch ((sound.selected, compact)) {
                (true, true) => l10n.soundsYoursShort,
                (true, false) => l10n.soundsYours,
                _ => l10n.soundsChoose,
              },
              semanticLabel: l10n.soundsChooseNamed(name),
              onChoose: sound.usable
                  ? () => unawaited(
                      ref.read(soundAuditionProvider.notifier).choose(sound),
                    )
                  : null,
              menu: ActionMenuButton(
                label: l10n.soundsMoreFor(name),
                filled: !sound.selected,
                actions: _actions(context, ref, l10n),
              ),
            ),
    );
    if (!sound.locked) return card;
    // A locked card has no menu: a screen reader still gets this action.
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.reportAction): () =>
            _report(context, ref),
      },
      child: card,
    );
  }

  static ({String? playingId, Set<String> withoutExample}) _playback(
    SoundAuditionState state,
  ) => (playingId: state.playingId, withoutExample: state.withoutExample);

  Widget _price(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    String name,
  ) {
    final compact = context.metrics.compact;
    final price = sound.price!;
    final points = ref.watch(spendablePointsProvider);
    if (points != null && points < price) {
      final missing = price - points;
      return MissingPoints(
        label: compact
            ? l10n.soundsMissingShort(missing)
            : l10n.soundsMissing(price, missing),
        progress: points / price,
      );
    }
    return UnlockButton(
      label: compact ? l10n.soundsPoints(price) : l10n.soundsUnlockFor(price),
      semanticLabel: l10n.soundsUnlockNamed(name, price),
      onPressed: () {
        final audition = ref.read(soundAuditionProvider.notifier);
        unawaited(
          showSoundWindow(
            context,
            UnlockSoundWindow(sound: sound),
          ).whenComplete(() {
            if (context.mounted) audition.stop();
          }),
        );
      },
    );
  }

  List<MenuAction> _actions(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    if (!sound.added) {
      return [
        (
          icon: Icons.flag_outlined,
          label: l10n.reportAction,
          onSelected: () => _report(context, ref),
        ),
      ];
    }
    final entry = sound.entry;
    final refused = entry.proposalStatus == 'rejected';
    void open(Widget window) => unawaited(showSoundWindow(context, window));
    return [
      (
        icon: Icons.edit_outlined,
        label: l10n.soundfontsRename,
        onSelected: () => open(RenameSoundWindow(entry: entry)),
      ),
      // The server must have the sound, and it is proposed once unless refused.
      if (entry.remoteId != null && (entry.proposalStatus == null || refused))
        (
          icon: Icons.public,
          label: refused ? l10n.soundsProposeAgain : l10n.soundsPropose,
          onSelected: () => open(ProposeSoundWindow(entry: entry)),
        ),
      if (ref.watch(proposedSoundsProvider).isNotEmpty)
        (
          icon: Icons.schedule,
          label: l10n.soundsProposed,
          onSelected: () => open(const ProposedSoundsWindow()),
        ),
      (
        icon: Icons.delete_outline,
        label: l10n.soundsDelete,
        onSelected: () => open(DeleteSoundWindow(entry: entry)),
      ),
    ];
  }

  /// A report needs an account: without one, the sheet could only fail.
  void _report(BuildContext context, WidgetRef ref) {
    if (ref.read(sessionNotifierProvider) is! SessionAuthenticated) {
      showAppToast(
        Overlay.of(context, rootOverlay: true),
        AppLocalizations.of(context).reportSignInRequired,
      );
      return;
    }
    unawaited(
      showReportContentSheet(
        context,
        target: ReportTarget.soundFont,
        targetId: sound.id,
      ),
    );
  }
}
