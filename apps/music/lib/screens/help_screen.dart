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

import '../components/cards.dart';
import '../components/discord_invitation.dart';
import '../components/page_frame.dart';
import '../components/panel.dart';
import '../components/question_tile.dart';
import '../components/search_field.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/sign_painter.dart';
import '../state/coaching_notifier.dart';
import '../state/help_questions.dart';
import '../state/instrument_context.dart';
import '../state/practice_places.dart';
import '../state/search_text.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/app_snackbar.dart';
import 'notation_glossary_screen.dart';
import '../components/text_height.dart';

/// Opens the help from any stable entry point (the settings, the home).
///
/// [question] is the one already open, for a button that promises its answer.
void openHelp(BuildContext context, {HelpQuestion? question}) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => HelpScreen(question: question)));

/// The help: reading music, the guided tour again, and the questions players
/// ask, with a search.
///
/// Deliberately covers only what a *player* does: moderation is backstage and
/// never surfaced here.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key, this.question});

  final HelpQuestion? question;

  @override
  Widget build(BuildContext context) =>
      RedesignTheme(child: _HelpPage(question));
}

class _HelpPage extends ConsumerWidget {
  const _HelpPage(this.question);

  final HelpQuestion? question;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    if (context.isUpright) return _UprightHelp(question);
    final query = ref.watch(helpQuestionsProvider.select((s) => s.query));
    return PageFrame(
      title: l10n.helpTitle,
      contentTop: context.byFormat(phone: 66, tablet: 108, desktop: 112),
      trailing: SizedBox(
        width: compact ? 300 : 440,
        child: SearchField(
          hint: l10n.helpSearchHint,
          clearLabel: l10n.helpSearchClear,
          query: query,
          onChanged: ref.read(helpQuestionsProvider.notifier).search,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: PageFrame.bottomOf(context)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: compact ? 12 : 20,
          children: [
            // As drawn: 286 beside 436 on a phone.
            Expanded(
              flex: context.byFormat(phone: 392, tablet: 416, desktop: 420),
              child: const _Guides(),
            ),
            Expanded(
              flex: context.byFormat(phone: 608, tablet: 584, desktop: 580),
              child: _Questions(question),
            ),
          ],
        ),
      ),
    );
  }
}

/// One column that scrolls: reading music, the questions, the guided tour. The
/// search waits behind a button, and its answers are alone on the page.
///
/// Drawings: `Refonte-aide-profil-debout-*`.
class _UprightHelp extends ConsumerStatefulWidget {
  const _UprightHelp(this.question);

  final HelpQuestion? question;

  @override
  ConsumerState<_UprightHelp> createState() => _UprightHelpState();
}

class _UprightHelpState extends ConsumerState<_UprightHelp> {
  bool _searching = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final questions = ref.read(helpQuestionsProvider.notifier);
    final query = ref.watch(helpQuestionsProvider.select((s) => s.query));
    final searching = _searching || query.isNotEmpty;
    return PageFrame(
      title: l10n.helpTitle,
      trailing: searching
          ? SizedBox(
              width: 300,
              child: SearchField(
                hint: l10n.helpSearchHint,
                clearLabel: l10n.helpSearchClear,
                query: query,
                onChanged: questions.search,
                autofocus: true,
                onClosed: () {
                  questions.search('');
                  setState(() => _searching = false);
                },
              ),
            )
          : IconButton(
              key: const Key('help-search-open'),
              onPressed: () => setState(() => _searching = true),
              tooltip: l10n.helpSearchHint,
              icon: const Icon(Icons.search),
            ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: PageFrame.bottomOf(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 20,
          children: [
            if (query.isEmpty) const _ReadingCard(),
            _Questions(widget.question),
            if (query.isEmpty) const _TourCard(),
          ],
        ),
      ),
    );
  }
}

/// Reading music, then the guided tour.
class _Guides extends StatelessWidget {
  const _Guides();

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.metrics.compact ? 12 : 20,
          children: const [
            Expanded(child: _ReadingCard()),
            _TourCard(),
          ],
        ),
      ),
    ],
  );
}

class _ReadingCard extends ConsumerWidget {
  const _ReadingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final margin = compact ? 16.0 : 28.0;
    final percussion =
        ref.watch(effectiveInstrumentContextProvider) == AppInstrument.drums;
    if (context.isUpright) return _upright(l10n, percussion: percussion);
    return PaperSurface(
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: compact ? 0 : 36),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: compact ? 90 : 190),
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      painter: SignSamplePainter(
                        space: compact ? 11 : 23,
                        margin: margin,
                        tokens: context.tokens,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _GuideText(
              title: percussion ? l10n.signsTitleDrums : l10n.signsTitle,
              titleSize: compact ? TitleSize.s22 : TitleSize.s36,
              text: compact ? l10n.helpSignsTextShort : l10n.helpSignsTextLong,
              textSize: compact ? TextSize.s14 : TextSize.s18,
              gap: compact ? 6 : 25,
              action: FilledButton(
                key: const Key('help-open-notation-glossary'),
                onPressed: () => openNotationGlossary(context),
                child: Text(l10n.helpSignsOpen),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _upright(AppLocalizations l10n, {required bool percussion}) =>
      PaperSurface(
        child: Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 124,
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: SignSamplePainter(
                      space: 14,
                      margin: 28,
                      tokens: context.tokens,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 4, 28, 20),
                child: Row(
                  spacing: Gaps.md,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              percussion
                                  ? l10n.signsTitleDrums
                                  : l10n.signsTitle,
                              style: context.type.title(TitleSize.s28),
                            ),
                          ),
                          Text(
                            l10n.helpSignsTextShort,
                            style: context.type.muted(TextSize.s16),
                          ),
                        ],
                      ),
                    ),
                    WideButton(
                      width: 170,
                      child: FilledButton(
                        key: const Key('help-open-notation-glossary'),
                        onPressed: () => openNotationGlossary(context),
                        child: Text(l10n.helpSignsOpen),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// Shows the guided tour again. The controls it points at live in the player,
/// so it is *armed* here and runs the next time a score is opened: the card says
/// so rather than pretending it starts now.
class _TourCard extends ConsumerWidget {
  const _TourCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final armed = ref.watch(coachingProvider.select((s) => s.replayArmed));
    return Card(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: context.isUpright
              ? 190
              : context.byFormat(phone: 138, tablet: 260, desktop: 234),
        ),
        child: _GuideText(
          title: l10n.helpTourTitle,
          titleSize: compact
              ? TitleSize.s17
              : context.isUpright
              ? TitleSize.s24
              : TitleSize.s26,
          titleWeight: FontWeight.w700,
          text: armed ? l10n.helpTourArmed : l10n.helpTourText,
          textSize: compact ? TextSize.s13 : TextSize.s18,
          top: compact ? 10 : 22,
          between: compact ? 2 : 11,
          gap: compact ? 6 : 9,
          action: OutlinedButton(
            key: const Key('help-replay-player-tour'),
            onPressed: armed
                ? null
                : () {
                    ref.read(coachingProvider.notifier).armPlayerTourReplay();
                    showAppSnackBar(
                      ScaffoldMessenger.of(context),
                      l10n.helpTourArmed,
                    );
                  },
            child: Text(l10n.helpTourStart),
          ),
        ),
      ),
    );
  }
}

/// A title, a sentence, and one button at the bottom.
class _GuideText extends StatelessWidget {
  const _GuideText({
    required this.title,
    required this.titleSize,
    required this.text,
    required this.textSize,
    required this.gap,
    required this.action,
    this.titleWeight = FontWeight.w800,
    this.top = 0,
    this.between = 0,
  });

  final String title;
  final TitleSize titleSize;
  final FontWeight titleWeight;
  final String text;
  final TextSize textSize;
  final double top;

  /// Space around the sentence.
  final double between;

  /// The least space above the button.
  final double gap;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final margin = compact ? 16.0 : 28.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, top, margin, compact ? 12 : 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: between,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: context.type.title(titleSize, weight: titleWeight),
                ),
              ),
              Text(text, style: context.type.muted(textSize)),
              SizedBox(height: gap),
            ],
          ),
          SizedBox(width: compact ? double.infinity : 220, child: action),
        ],
      ),
    );
  }
}

class _Questions extends ConsumerStatefulWidget {
  const _Questions(this.asked);

  /// Open on arrival, instead of the first one.
  final HelpQuestion? asked;

  @override
  ConsumerState<_Questions> createState() => _QuestionsState();
}

class _QuestionsState extends ConsumerState<_Questions> {
  ScrollController? _scroll;
  final _askedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.asked == null) return;
    // Held upright, the page brings the answer on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final asked = _askedKey.currentContext;
      if (asked != null && asked.isUpright) {
        unawaited(Scrollable.ensureVisible(asked, alignment: .1));
      }
    });
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  /// How many closed questions share the height left by the open one.
  static const _closed = 6;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final percussion =
        ref.watch(effectiveInstrumentContextProvider) == AppInstrument.drums;
    final state = ref.watch(helpQuestionsProvider);
    final freeing = ref.watch(practiceStepsProvider).free;
    final titles = <HelpQuestion>[];
    final answers = <HelpQuestion>[];
    for (final question in HelpQuestion.values) {
      final (title, answer) = _copy(
        l10n,
        question,
        compact: false,
        percussion: percussion,
        freeing: freeing,
      );
      final names = [
        title,
        // A ranking is made of scores, though its title has no such word.
        if (question == HelpQuestion.rankings) l10n.helpScoreQuestion,
      ];
      if (matchesNames(state.query, names)) titles.add(question);
      if (matchesNames(state.query, [...names, answer])) answers.add(question);
    }
    // An answer that has the word in passing would hide the question about it.
    final questions = titles.isEmpty ? answers : titles;
    final list = questions.isEmpty
        ? NothingFound(
            message: l10n.helpSearchNone,
            clearLabel: l10n.helpSearchClear,
            onClear: () => ref.read(helpQuestionsProvider.notifier).search(''),
          )
        : _list(questions, percussion: percussion);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Held upright, the page scrolls instead of the list.
          if (!context.isUpright)
            Expanded(child: list)
          else if (questions.isEmpty)
            SizedBox(height: heightForText(context, 260), child: list)
          else
            list,
          const DiscordInvitation.help(),
        ],
      ),
    );
  }

  Widget _list(List<HelpQuestion> questions, {required bool percussion}) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final state = ref.watch(helpQuestionsProvider);
    final freeing = ref.watch(practiceStepsProvider).free;
    final asked = widget.asked;
    final open = state.chosen
        ? state.open
        : state.query.isEmpty && asked != null && questions.contains(asked)
        ? asked
        : questions.first;
    final upright = context.isUpright;
    final openHeight = upright
        ? 218.0
        : context.byFormat(phone: 106.0, tablet: 206.0, desktop: 190.0);
    List<Widget> tiles(double closedHeight) => [
      for (final question in questions)
        if (_copy(
              l10n,
              question,
              compact: compact,
              percussion: percussion,
              freeing: freeing,
            )
            case (final title, final answer))
          QuestionTile(
            key: question == asked ? _askedKey : ValueKey(question),
            question: title,
            answer: answer,
            open: question == open,
            separated: question != questions.first,
            height: question == open ? openHeight : closedHeight,
            onPressed: () => ref
                .read(helpQuestionsProvider.notifier)
                .toggle(question, shown: question == open),
          ),
    ];
    if (upright) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: tiles(58),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final closedHeight = compact
            ? 48.0
            : ((constraints.maxHeight - openHeight) / _closed).clamp(
                76.0,
                94.0,
              );
        final before = open != null && open == asked
            ? questions.indexOf(open)
            : 0;
        return ListView(
          // Brings an answer from the end of the list on screen.
          controller: _scroll ??= ScrollController(
            initialScrollOffset: before * closedHeight,
          ),
          padding: EdgeInsets.zero,
          children: tiles(closedHeight),
        );
      },
    );
  }

  /// The question and its answer, for the instrument in force.
  static (String, String) _copy(
    AppLocalizations l10n,
    HelpQuestion question, {
    required bool compact,
    required bool percussion,
    required int freeing,
  }) => switch (question) {
    HelpQuestion.places => (
      l10n.helpPlacesQuestion,
      compact
          ? l10n.helpPlacesAnswerShort(freeing)
          : l10n.helpPlacesAnswer(freeing),
    ),
    HelpQuestion.score => (
      l10n.helpScoreQuestion,
      switch ((percussion, compact)) {
        (false, false) => l10n.helpScoreAnswer,
        (false, true) => l10n.helpScoreAnswerShort,
        (true, false) => l10n.helpScoreAnswerDrums,
        (true, true) => l10n.helpScoreAnswerDrumsShort,
      },
    ),
    HelpQuestion.wait => (
      l10n.helpWaitQuestion,
      percussion ? l10n.helpWaitAnswerDrums : l10n.helpWaitAnswer,
    ),
    HelpQuestion.points => (l10n.helpPointsQuestion, l10n.helpPointsAnswer),
    HelpQuestion.rankings => (
      l10n.helpRankingsQuestion,
      l10n.helpRankingsAnswer,
    ),
    HelpQuestion.profile => (l10n.helpProfileQuestion, l10n.helpProfileAnswer),
    HelpQuestion.device => (
      percussion ? l10n.helpDeviceQuestionDrums : l10n.helpDeviceQuestion,
      percussion ? l10n.helpDeviceAnswerDrums : l10n.helpDeviceAnswer,
    ),
    HelpQuestion.scoresKept => (
      l10n.helpScoresKeptQuestion,
      l10n.helpScoresKeptAnswer,
    ),
  };
}
