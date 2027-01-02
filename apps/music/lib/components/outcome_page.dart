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

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'full_page.dart';
import 'page_button.dart';

/// An action at the bottom of an [OutcomePage].
typedef OutcomeAction = ({String label, VoidCallback onPressed});

/// What an [OutcomePage] holds under its title: its drawings do not leave the
/// same room around each.
enum OutcomeKind { advice, gauge, choices }

/// One large sentence, what explains it, and what to do next. It fills a
/// `FullPage`.
///
/// Drawings: `Refonte-micro-*`, `Refonte-direct-absent-*`.
class OutcomePage extends StatelessWidget {
  const OutcomePage({
    super.key,
    required this.title,
    required this.text,
    required this.child,
    this.kind = OutcomeKind.advice,
    this.failed = false,
    this.otherWidth,
    this.main,
    this.other,
  });

  final String title;
  final String text;
  final Widget child;

  final OutcomeKind kind;

  /// The least width of [other], when its drawing makes it wider than usual.
  final double? otherWidth;

  /// Whether the title takes the error colour.
  final bool failed;
  final OutcomeAction? main;
  final OutcomeAction? other;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final centred = !compact;
    final align = centred ? TextAlign.center : TextAlign.start;
    final choices = kind == OutcomeKind.choices;
    final (lead, gap) = switch (kind) {
      OutcomeKind.advice => (
        context.byFormat<double>(phone: 10, tablet: 88, desktop: 58),
        context.byFormat<double>(phone: 14, tablet: 79, desktop: 52),
      ),
      OutcomeKind.gauge => (
        context.byFormat<double>(phone: 10, tablet: 98, desktop: 68),
        context.byFormat<double>(phone: 18, tablet: 69, desktop: 47),
      ),
      OutcomeKind.choices => (
        context.byFormat<double>(phone: 0, tablet: 70, desktop: 44),
        context.byFormat<double>(phone: 11, tablet: 50, desktop: 40),
      ),
    };
    final head = [
      SizedBox(height: lead),
      Semantics(
        header: true,
        child: Text(
          title,
          textAlign: align,
          style: context.type.title(
            switch ((compact, choices)) {
              (true, true) => TitleSize.s27,
              (true, false) => TitleSize.s30,
              (false, true) => TitleSize.s56,
              (false, false) => TitleSize.s60,
            },
            color: failed ? context.tokens.error : null,
            height: 1.2,
          ),
        ),
      ),
      SizedBox(height: compact ? 4 : 8),
      Text(
        text,
        textAlign: align,
        style: context.type.muted(
          !compact
              ? TextSize.s20
              : choices
              ? TextSize.s15
              : TextSize.s16,
        ),
      ),
      SizedBox(height: gap),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [...head, child],
            ),
          ),
        ),
        if (main != null || other != null) ...[
          SizedBox(height: compact ? Gaps.sm : Gaps.xl),
          ButtonScale(size: ButtonSize.page, child: _actions(compact)),
          SizedBox(height: FullPage.footOf(context)),
        ],
      ],
    );
  }

  Widget _actions(bool compact) {
    final buttons = [
      if (other case final other?)
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: otherWidth ?? (compact ? 220 : 280),
          ),
          child: PageButton(
            key: const Key('outcome-other'),
            label: other.label,
            size: ButtonSize.pageOther,
            onPressed: other.onPressed,
          ),
        ),
      if (main case final main?)
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: switch (kind) {
              OutcomeKind.advice => compact ? 240 : 300,
              OutcomeKind.gauge => compact ? 300 : 340,
              OutcomeKind.choices => compact ? 260 : 340,
            },
          ),
          child: FilledButton(
            key: const Key('outcome-main'),
            onPressed: main.onPressed,
            child: Text(main.label),
          ),
        ),
    ];
    return OverflowBar(
      alignment: !compact
          ? MainAxisAlignment.center
          : buttons.length > 1
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.end,
      overflowAlignment: OverflowBarAlignment.center,
      spacing: Gaps.xl,
      overflowSpacing: Gaps.sm,
      children: buttons,
    );
  }
}

/// A thing to check, in an [AdviceCards].
typedef Advice = ({IconData icon, String title, String text});

/// Things to check, side by side.
///
/// Drawings: `Refonte-micro-rien-*`, `Refonte-micro-refuse-*`,
/// `Refonte-direct-absent-*`.
class AdviceCards extends StatelessWidget {
  const AdviceCards(this.advice, {super.key});

  final List<Advice> advice;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: compact ? 12 : 24,
        children: [
          for (final (:icon, :title, :text) in advice)
            Expanded(
              child: Card(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: context.byFormat(
                      phone: 204,
                      tablet: 330,
                      desktop: 290,
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 18 : 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: compact ? 24 : 40,
                          backgroundColor: context.tokens.raised,
                          foregroundColor: context.tokens.text,
                          child: Icon(icon, size: compact ? 25 : 42),
                        ),
                        SizedBox(
                          height: context.byFormat(
                            phone: 12,
                            tablet: 30,
                            desktop: 20,
                          ),
                        ),
                        Text(
                          title,
                          style: context.type.title(
                            compact ? TitleSize.s19 : TitleSize.s30,
                          ),
                        ),
                        SizedBox(
                          height: context.byFormat(
                            phone: 4,
                            tablet: 15,
                            desktop: 10,
                          ),
                        ),
                        Text(
                          text,
                          style: context.type.muted(
                            compact ? TextSize.s15 : TextSize.s18,
                            height: 1.4,
                          ),
                        ),
                      ],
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
