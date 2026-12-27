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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../components/quiet_buttons.dart';
import '../../components/first_launch_cards.dart';
import '../../components/language_menu.dart';
import '../../components/segmented_tabs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/app_language.dart';
import '../../state/app_locale.dart';
import '../../state/drums_access.dart';
import '../../state/first_pieces.dart';
import '../../state/instrument_context.dart';
import '../../state/onboarding_notifier.dart';
import '../../state/performance_scoring.dart';
import '../../state/score_catalog.dart';
import '../../state/session_notifier.dart';
import '../../theme/cymbra_metrics.dart';
import '../../theme/cymbra_type.dart';
import '../../theme/redesign_theme.dart';
import '../open_score.dart';
import 'sign_in_invitation.dart';

/// The first launch (change: ask-music-instrument-at-first-launch): which
/// instrument, then which piece, then the player. No account is needed, and
/// every page can be skipped.
///
/// Drawings: `Refonte-premier-lancement-*`, `Refonte-premier-morceau-*`,
/// `Refonte-premier-morceau-batterie-*`.
class FirstLaunchScreen extends ConsumerStatefulWidget {
  const FirstLaunchScreen({super.key});

  @override
  ConsumerState<FirstLaunchScreen> createState() => _FirstLaunchScreenState();
}

class _FirstLaunchScreenState extends ConsumerState<FirstLaunchScreen> {
  /// Whether the instrument is asked. Decided once: drums that appear later
  /// never change the page under the finger, the home tells about them.
  late final bool _asks = ref.read(drumsEnabledProvider);

  late AppInstrument? _instrument = _asks ? null : AppInstrument.keyboard;

  void _choose(AppInstrument instrument) {
    ref.read(instrumentContextProvider.notifier).select(instrument);
    _markAsked();
    setState(() => _instrument = instrument);
  }

  void _markAsked() {
    if (_asks) ref.read(instrumentContextProvider.notifier).markChoiceOffered();
  }

  /// Every way out without an account: enter guest mode, then leave the first
  /// launch (change: open-app-without-sign-in-wall). Guest comes FIRST — the
  /// gate hands over to the session routing as soon as the first launch is
  /// complete, and an unauthenticated session at that frame would flash the
  /// entry screen. Both notifiers are read up front: entering guest mode swaps
  /// this page out of the tree, so `ref` is not usable after the first await.
  Future<void> _continueAsGuest() async {
    _markAsked();
    final session = ref.read(sessionNotifierProvider.notifier);
    final onboarding = ref.read(onboardingProvider.notifier);
    await session.continueAsGuest();
    onboarding.completeWelcome();
  }

  /// Leaving the sign-in surface without authenticating returns here; signing
  /// in takes this page out of the tree, so the notifiers are read up front.
  Future<void> _signIn() async {
    final onboarding = ref.read(onboardingProvider.notifier);
    final instrument = ref.read(instrumentContextProvider.notifier);
    if (!await openSignIn(context, ref)) return;
    if (_asks) instrument.markChoiceOffered();
    onboarding.completeWelcome();
  }

  /// Plays an included piece through the real player and scoring. After a
  /// finished run an account is offered, once; whatever the answer, the first
  /// launch is over. Without a finished run, the pieces are still there.
  Future<void> _play(CatalogEntry entry) async {
    final onboarding = ref.read(onboardingProvider.notifier)..clearTryRun();
    await openScore(context, ref, entry);
    if (!mounted) return;
    final score = ref.read(onboardingProvider).tryRunScore;
    if (score == null) return;
    onboarding.clearTryRun();
    final signedIn = await inviteAfterFirstRun(
      context,
      ref,
      entry: entry,
      score: score,
    );
    if (signedIn) {
      onboarding.completeWelcome();
    } else if (mounted) {
      await _continueAsGuest();
    }
  }

  @override
  Widget build(BuildContext context) {
    final instrument = _instrument;
    final question = _asks && instrument != null;
    return _TryRunListener(
      child: PopScope(
        canPop: !question,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) setState(() => _instrument = null);
        },
        child: RedesignTheme(
          child: instrument == null
              ? _InstrumentPage(
                  onChosen: _choose,
                  onSignIn: _signIn,
                  onSkip: _continueAsGuest,
                )
              : _PiecesPage(
                  instrument: instrument,
                  onPlay: _play,
                  onBack: question
                      ? () => setState(() => _instrument = null)
                      : null,
                  onSignIn: _signIn,
                  onSkip: _continueAsGuest,
                ),
        ),
      ),
    );
  }
}

class _InstrumentPage extends ConsumerWidget {
  const _InstrumentPage({
    required this.onChosen,
    required this.onSignIn,
    required this.onSkip,
  });

  final ValueChanged<AppInstrument> onChosen;
  final VoidCallback onSignIn;
  final VoidCallback onSkip;

  /// In the order of the drawing.
  static const _languages = [
    AppLanguage.fr,
    AppLanguage.en,
    AppLanguage.it,
    AppLanguage.es,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final piano = ref.watch(firstPiecesProvider(AppInstrument.keyboard));
    return _PageLayout(
      top: [
        Flexible(
          child: Text(
            'Cymbra',
            maxLines: 1,
            style: context.type.title(compact ? TitleSize.s22 : TitleSize.s32),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: compact ? 372 : 470),
          child: SegmentedTabs<AppLanguage>(
            values: _languages,
            selected: _currentLanguage(ref),
            labelOf: (language) => language.nativeName,
            onSelected: ref.read(appLocaleProvider.notifier).select,
            onCard: true,
            expand: true,
            textSize: compact ? TextSize.s14 : TextSize.s16,
          ),
        ),
      ],
      title: l10n.firstLaunchTitle,
      titleSize: compact ? TitleSize.s32 : TitleSize.s64,
      text: compact ? l10n.firstLaunchTextShort : l10n.firstLaunchText,
      cards: [
        InstrumentCard(
          key: const Key('first-launch-piano'),
          label: l10n.instrumentKeyboard,
          openingNotes: piano.firstOrNull?.entry.openingNotes,
          drums: false,
          onPressed: () => onChosen(AppInstrument.keyboard),
        ),
        InstrumentCard(
          key: const Key('first-launch-drums'),
          label: l10n.instrumentDrums,
          openingNotes: null,
          drums: true,
          onPressed: () => onChosen(AppInstrument.drums),
        ),
      ],
      foot: [
        _SignInLink(onPressed: onSignIn),
        _SkipLink(onPressed: onSkip),
      ],
    );
  }
}

class _PiecesPage extends ConsumerWidget {
  const _PiecesPage({
    required this.instrument,
    required this.onPlay,
    required this.onBack,
    required this.onSignIn,
    required this.onSkip,
  });

  final AppInstrument instrument;
  final ValueChanged<CatalogEntry> onPlay;

  /// To the instruments; `null` when they were not asked. This is then the first
  /// page, which keeps the language and the way to an existing account.
  final VoidCallback? onBack;
  final VoidCallback onSignIn;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return _PageLayout(
      top: [
        if (onBack case final onBack?)
          Transform.translate(
            offset: const Offset(-12, 0),
            child: IconButton(
              key: const Key('first-launch-back'),
              onPressed: onBack,
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: Icon(Icons.arrow_back, size: compact ? 24 : 28),
            ),
          )
        else
          Flexible(child: _SignInLink(onPressed: onSignIn)),
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onBack == null)
                LanguageMenu(
                  current: _currentLanguage(ref),
                  onSelected: ref.read(appLocaleProvider.notifier).select,
                ),
              Flexible(child: _SkipLink(onPressed: onSkip)),
            ],
          ),
        ),
      ],
      title: l10n.firstPieceTitle,
      titleSize: compact ? TitleSize.s30 : TitleSize.s60,
      text: compact ? null : l10n.firstPieceText,
      cards: [
        for (final piece in ref.watch(firstPiecesProvider(instrument)))
          FirstPieceCard(
            key: Key('first-piece-${piece.entry.id}'),
            openingNotes: piece.entry.openingNotes,
            drums: piece.entry.instrument == ScoreInstrument.percussion,
            title: piece.entry.displayTitle(l10n),
            level: piece.entry.level.localizedLabel(l10n),
            length: _length(l10n, piece),
            onPressed: () => onPlay(piece.entry),
          ),
      ],
    );
  }

  static String _length(AppLocalizations l10n, FirstPiece piece) =>
      switch (piece.rhythm) {
        null => l10n.firstPieceBars(piece.bars),
        FirstPieceRhythm.quarters => l10n.firstPieceBarsQuarters(piece.bars),
        FirstPieceRhythm.eighths => l10n.firstPieceBarsEighths(piece.bars),
        FirstPieceRhythm.openHiHat => l10n.firstPieceBarsOpenHiHat(piece.bars),
      };
}

AppLanguage _currentLanguage(WidgetRef ref) =>
    AppLanguage.fromCode(ref.watch(appLocaleProvider).languageCode) ??
    AppLanguage.en;

/// Both pages: a line at the top, a title, cards that take the height left, and
/// a line at the bottom. Everything scrolls when the window is too low.
class _PageLayout extends StatelessWidget {
  const _PageLayout({
    required this.top,
    required this.title,
    required this.titleSize,
    required this.text,
    required this.cards,
    this.foot,
  });

  final List<Widget> top;
  final String title;
  final TitleSize titleSize;

  /// Beside the title on a phone, under it elsewhere.
  final String? text;
  final List<Widget> cards;
  final List<Widget>? foot;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = context.metrics.compact;
          final least = compact ? 330.0 : 620.0;
          return SingleChildScrollView(
            child: SizedBox(
              height: constraints.maxHeight < least
                  ? least
                  : constraints.maxHeight,
              child: compact
                  ? _phone(context)
                  : _large(context, constraints.maxHeight),
            ),
          );
        },
      ),
    ),
  );

  Widget _phone(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 10, 16, foot == null ? 20 : 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line(48, top),
        const SizedBox(height: 5),
        Row(
          spacing: Gaps.lg,
          children: [
            Expanded(flex: 3, child: _title(context)),
            if (text case final text?)
              Expanded(
                flex: 2,
                child: Text(
                  text,
                  maxLines: 2,
                  textAlign: TextAlign.end,
                  style: context.type.muted(TextSize.s14),
                ),
              ),
          ],
        ),
        const SizedBox(height: Gaps.sm),
        Expanded(child: _cards(14)),
        if (foot case final foot?) ...[const SizedBox(height: 6), _foot(foot)],
      ],
    ),
  );

  Widget _large(BuildContext context, double height) {
    final tall = height > 960;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        48,
        tall ? 60 : 28,
        48,
        foot != null ? (tall ? 48 : 30) : (tall ? 56 : 48),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _line(52, top),
          SizedBox(height: tall ? 45 : 35),
          _title(context),
          if (text case final text?)
            Text(text, style: context.type.muted(TextSize.s20)),
          SizedBox(height: tall ? 22 : 32),
          Expanded(child: _cards(foot == null ? 24 : 28)),
          if (foot case final foot?) ...[
            const SizedBox(height: Gaps.xl),
            _foot(foot),
          ],
        ],
      ),
    );
  }

  Widget _title(BuildContext context) => Semantics(
    header: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(title, style: context.type.title(titleSize, height: 1.4)),
    ),
  );

  Widget _cards(double gap) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: gap,
    children: [for (final card in cards) Expanded(child: card)],
  );

  static Widget _line(double height, List<Widget> children) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: height),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: children,
    ),
  );

  static Widget _foot(List<Widget> children) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [for (final child in children) Flexible(child: child)],
    ),
  );
}

class _SignInLink extends StatelessWidget {
  const _SignInLink({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    key: const Key('first-launch-sign-in'),
    onPressed: onPressed,
    child: Text(AppLocalizations.of(context).firstLaunchSignIn),
  );
}

class _SkipLink extends StatelessWidget {
  const _SkipLink({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => QuietButton(
    key: const Key('first-launch-skip'),
    onPressed: onPressed,
    label: AppLocalizations.of(context).firstLaunchSkip,
  );
}

/// Dedicated listener (CLAUDE.md rule): a scored run finished during the
/// no-account try — record it on the onboarding notifier so the first launch can
/// offer sign-in once the player is left. It stays mounted under the pushed
/// player, so the summary is observed even though this page is not visible.
class _TryRunListener extends ConsumerWidget {
  const _TryRunListener({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(performanceScorerProvider.select((s) => s.lastResult), (
      previous,
      next,
    ) {
      if (next != null && !identical(next, previous)) {
        ref
            .read(onboardingProvider.notifier)
            .markTryRunFinished(next.overallSyncPct);
      }
    });
    return child;
  }
}
