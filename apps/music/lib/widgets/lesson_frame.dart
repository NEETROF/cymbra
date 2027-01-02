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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../components/buttons.dart';
import '../components/cards.dart';
import '../components/fitted_title.dart';
import '../components/paper_actions.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../state/note_label.dart' show NoteName;
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'reading_aid.dart' show namingConventionOf;

/// The name of a note inside a sentence or on a key, as the drawings write it:
/// "ré" with the syllables, "D" with the letters.
String lessonNoteName(BuildContext context, NoteName name) {
  final naming = namingConventionOf(context);
  final label = name.label(solfege: naming.solfege, frenchRe: naming.frenchRe);
  return naming.solfege ? label.toLowerCase() : label;
}

/// What the lesson offers at the bottom of the paper, whatever the step shows.
///
/// The lesson provides it and [LessonFrame] draws it, so that a step knows
/// nothing of the steps around it.
class LessonControls extends InheritedWidget {
  const LessonControls({
    super.key,
    required this.onBack,
    required this.onNext,
    required this.onSkip,
    this.isLast = false,
    this.skipLabel,
    required super.child,
  });

  /// Each is null when it is not offered now.
  final VoidCallback? onBack;
  final VoidCallback? onNext;
  final VoidCallback? onSkip;
  final bool isLast;

  /// In place of "skip", where not doing a step is an answer.
  final String? skipLabel;

  static LessonControls? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LessonControls>();

  @override
  bool updateShouldNotify(LessonControls old) =>
      old.onBack != onBack ||
      old.onNext != onNext ||
      old.onSkip != onSkip ||
      old.isLast != isLast ||
      old.skipLabel != skipLabel;
}

/// The format of the drawings to follow. A large tablet counts as a desktop for
/// the rest of the app, but its drawings are those of a tablet.
DeviceClass drawnFormatOf(BuildContext context) => context.isPhoneLayout
    ? DeviceClass.phone
    : isDesktopOrWebPlatform
    ? DeviceClass.desktop
    : DeviceClass.tablet;

/// What the sentence under a step says of the answer.
enum LessonNoteTone { plain, right, wrong }

/// What the player answers with, below the paper.
enum LessonAnswerKind { keyboard, choices }

/// One step of a lesson: the question on the paper, the answer below it.
///
/// The [body] gets all the height left by the words. When a small screen or a
/// large text leaves too little of it, the paper scrolls.
///
/// Drawings: `Refonte-lecon-*`.
class LessonFrame extends StatelessWidget {
  const LessonFrame({
    super.key,
    this.prompt = '',
    this.promptStart,
    this.promptSize,
    this.body,
    this.bodyLeast,
    this.note = '',
    this.noteTone = LessonNoteTone.plain,
    this.footer,
    this.answer,
    this.answerKind = LessonAnswerKind.choices,
  });

  final String prompt;

  /// Said before [prompt], in the colour of a mistake.
  final String? promptStart;
  final TitleSize? promptSize;
  final Widget? body;

  /// The height under which [body] cannot be read.
  final double? bodyLeast;

  /// A sentence under the body, read aloud when it changes.
  final String note;
  final LessonNoteTone noteTone;

  /// Between "back" and "next".
  final Widget? footer;
  final Widget? answer;
  final LessonAnswerKind answerKind;

  double _answerHeight(BuildContext context, double available) {
    final device = drawnFormatOf(context);
    final drawn = switch (answerKind) {
      LessonAnswerKind.keyboard => switch (device) {
        DeviceClass.phone => 122.0,
        DeviceClass.tablet => 248.0,
        DeviceClass.desktop => 220.0,
      },
      LessonAnswerKind.choices => switch (device) {
        DeviceClass.phone => 92.0,
        DeviceClass.tablet => 168.0,
        DeviceClass.desktop => 150.0,
      },
    };
    // A shorter screen keeps the drawn share between paper and answer.
    return math.min(drawn, available * .33);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.metrics.compact ? 8 : 16,
      children: [
        Expanded(
          child: PaperSurface(child: Builder(builder: _paper)),
        ),
        if (answer case final answer?)
          SizedBox(
            height: _answerHeight(context, constraints.maxHeight),
            child: answer,
          ),
      ],
    ),
  );

  Widget _paper(BuildContext context) {
    final compact = context.metrics.compact;
    final margin = compact ? 14.0 : 28.0;
    final controls = LessonControls.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    return Stack(
      children: [
        Positioned.fill(child: LayoutBuilder(builder: _words)),
        Positioned(
          left: margin,
          right: margin,
          bottom: margin,
          child: Row(
            children: [
              if (controls?.onBack case final onBack?)
                RoundAction(
                  key: const Key('lesson-back'),
                  icon: Icons.arrow_back,
                  label: l10n.lessonPrevious,
                  onPressed: onBack,
                ),
              Expanded(child: Center(child: footer)),
              if (controls?.onNext case final onNext?)
                ButtonScale(
                  size: compact ? ButtonSize.medium : ButtonSize.large,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: compact ? 118 : 172),
                    child: FilledButton.icon(
                      key: const Key('lesson-next'),
                      onPressed: onNext,
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.chevron_right),
                      label: Text(
                        controls!.isLast ? l10n.lessonFinish : l10n.lessonNext,
                      ),
                    ),
                  ),
                )
              else if (controls?.onSkip case final onSkip?)
                DiscreetButton(
                  key: const Key('lesson-skip'),
                  label: controls!.skipLabel ?? l10n.lessonSkip,
                  onPressed: onSkip,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _words(BuildContext context, BoxConstraints paper) {
    final compact = context.metrics.compact;
    final width = paper.maxWidth;
    final promptWidth = compact ? width - 60 : math.min(1000.0, width - 60);
    // On a phone, the sentence sits between "back" and "next".
    final noteWidth = compact ? width - 240 : math.min(900.0, width - 60);
    final beside = compact && answer != null && footer == null;
    final size = promptSize ?? (compact ? TitleSize.s19 : TitleSize.s32);
    final promptSpan = TextSpan(
      style: context.type.lessonPrompt(size),
      children: [
        if (promptStart case final start?)
          TextSpan(
            text: '$start ',
            style: context.type.lessonPrompt(size, color: context.tokens.error),
          ),
        TextSpan(text: prompt),
      ],
    );
    final noteStyle = context.type.text(
      compact ? TextSize.s16 : TextSize.s24,
      weight: noteTone == LessonNoteTone.plain
          ? FontWeight.w500
          : FontWeight.w600,
      color: switch (noteTone) {
        LessonNoteTone.plain => null,
        LessonNoteTone.right => context.tokens.success,
        LessonNoteTone.wrong => context.tokens.error,
      },
    );
    final hasPrompt = prompt.isNotEmpty || promptStart != null;
    // A large question stands alone: it starts lower.
    final top = switch (size) {
      TitleSize.s46 => 70.0,
      TitleSize.s25 => 20.0,
      _ => compact ? 12.0 : 34.0,
    };
    final promptHeight = hasPrompt
        ? _heightOf(context, promptSpan, promptWidth)
        : 0.0;
    final noteHeight = note.isEmpty
        ? 0.0
        : _heightOf(context, TextSpan(text: note, style: noteStyle), noteWidth);
    // Under the sentence, the buttons; under a body alone, a little air, as
    // it stands between them.
    final bottom = note.isEmpty
        ? (compact ? 4.0 : (answer == null ? 20.0 : 64.0))
        : beside
        ? 39.0
        : answer == null
        ? (compact ? 72.0 : 150.0)
        : (compact ? 62.0 : 116.0);
    final gap = compact ? 4.0 : 16.0;
    final taken =
        top +
        promptHeight +
        (hasPrompt ? gap : 0) +
        (note.isEmpty ? 0 : gap + noteHeight) +
        bottom;
    final least = body == null ? 0.0 : bodyLeast ?? (compact ? 84.0 : 180.0);
    final fits = paper.maxHeight - taken >= least;
    return SingleChildScrollView(
      physics: fits ? const NeverScrollableScrollPhysics() : null,
      child: Column(
        children: [
          SizedBox(height: top),
          if (hasPrompt) ...[
            SizedBox(
              width: balancedWidth(context, promptSpan, promptWidth),
              child: Text.rich(promptSpan, textAlign: TextAlign.center),
            ),
            SizedBox(height: gap),
          ],
          SizedBox(
            width: width,
            height: math.max(least, paper.maxHeight - taken),
            child: body,
          ),
          if (note.isNotEmpty) ...[
            SizedBox(height: gap),
            Padding(
              padding: EdgeInsets.only(right: beside ? 88 : 0),
              child: SizedBox(
                width: compact
                    ? noteWidth
                    : balancedWidth(
                        context,
                        TextSpan(text: note, style: noteStyle),
                        noteWidth,
                      ),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    note,
                    textAlign: compact ? TextAlign.start : TextAlign.center,
                    style: noteStyle,
                  ),
                ),
              ),
            ),
          ],
          SizedBox(
            height: fits ? bottom : math.max(bottom, compact ? 66 : 104),
          ),
        ],
      ),
    );
  }

  static double _heightOf(BuildContext context, TextSpan text, double width) {
    final painter = TextPainter(
      text: text,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      textAlign: TextAlign.center,
    )..layout(maxWidth: width);
    final height = painter.height;
    painter.dispose();
    return height;
  }
}
