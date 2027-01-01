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

import '../components/buttons.dart';
import '../components/faded_bottom.dart';
import '../components/full_page.dart';
import '../components/kit_picture.dart';
import '../components/kit_piece_icon.dart';
import '../components/outcome_page.dart';
import '../components/page_button.dart';
import '../components/step_bar.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/drum_calibration.dart';
import '../state/drum_calibration_notifier.dart';
import '../state/drum_input_mapping.dart';
import '../state/drum_input_mapping_notifier.dart';
import '../state/drum_kit.dart';
import '../state/player_notifier.dart';
import '../state/struck_piece.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/keep_screen_awake.dart';
import '../widgets/kit_parts.dart';
import '../widgets/kit_piece_labels.dart';
import '../widgets/plug_advice.dart';
import 'midi_monitor_screen.dart';
import 'open_area.dart';

/// Opens the kit setup over the whole window (change:
/// add-drum-input-calibration).
///
/// A page of its own rather than a section of the settings: the settings pause
/// the session, and this needs the strokes to keep sounding.
///
/// [forPiece] shows only what the loaded score is played on, and says so.
Future<void> openDrumCalibration(
  BuildContext context, {
  bool forPiece = false,
}) => pushFullScreen(context, DrumCalibrationScreen(forPiece: forPiece));

/// Teaches the app which pad is which piece, then shows what is set.
///
/// Drawings: `Refonte-batterie-regler-*`.
class DrumCalibrationScreen extends StatelessWidget {
  const DrumCalibrationScreen({super.key, this.forPiece = false});

  final bool forPiece;

  @override
  Widget build(BuildContext context) =>
      // The pass is played on the kit, never on the device (change:
      // keep-play-surfaces-awake).
      KeepScreenAwake(
        child: RedesignTheme(child: _KitSetup(forPiece: forPiece)),
      );
}

class _KitSetup extends ConsumerWidget {
  const _KitSetup({required this.forPiece});

  final bool forPiece;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connected = ref.watch(
      playerProvider.select(
        (p) => p.midiConnected && p.connectedDevice != null,
      ),
    );
    final pass = ref.watch(drumCalibrationProvider);
    if (!connected) return const _NoKit();
    return pass.isRunning ? _Pass(pass) : _Kit(forPiece: forPiece);
  }
}

class _NoKit extends StatelessWidget {
  const _NoKit();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FullPage(
      title: l10n.kitTitle,
      child: OutcomePage(
        key: const Key('calibration-no-device'),
        title: l10n.livePlugKit,
        text: l10n.kitPlugText,
        child: AdviceCards(plugAdvice(l10n, drums: true)),
      ),
    );
  }
}

/// One piece at a time: the kit shows where it is.
class _Pass extends ConsumerWidget {
  const _Pass(this.pass);

  final CalibrationState pass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(drumCalibrationProvider.notifier);
    final compact = context.metrics.compact;
    final piece = pass.currentPiece;
    if (piece == null) return const SizedBox.shrink();
    final step = l10n.kitSetupStep(pass.step + 1, pass.total);
    final asked = kitPieceInSentence(l10n, piece);
    final conflict = pass.conflict;
    final taken = conflict == null
        ? null
        : kitPieceInSentence(l10n, conflict.heldBy);

    final title = Semantics(
      header: true,
      liveRegion: true,
      child: Text(
        taken == null
            ? l10n.kitSetupHit(asked.gender, asked.name)
            : l10n.kitSetupTaken(taken.gender, taken.name),
        key: Key(taken == null ? 'calibration-prompt' : 'calibration-conflict'),
        textAlign: compact ? TextAlign.start : TextAlign.center,
        style: context.type.title(
          context.byFormat(
            phone: taken == null ? TitleSize.s38 : TitleSize.s30,
            tablet: TitleSize.s68,
            desktop: TitleSize.s60,
          ),
          color: taken == null ? null : context.tokens.error,
          height: 1.15,
        ),
      ),
    );
    final text = Text(
      taken != null
          ? l10n.kitSetupTakenText
          : kCalibrationAuxPieceOrder.contains(piece)
          ? l10n.kitSetupExtraPads
          : l10n.kitSetupOnce,
      key: Key(
        taken == null && kCalibrationAuxPieceOrder.contains(piece)
            ? 'calibration-aux-hint'
            : 'calibration-waiting',
      ),
      textAlign: compact ? TextAlign.start : TextAlign.center,
      style: context.type.muted(compact ? TextSize.s16 : TextSize.s20),
    );
    final drawn = drawnKitPieces([
      [?conflict?.heldBy],
      [piece],
      pass.mapping.byPiece.keys,
      pass.pieces,
    ]);
    final picture = KitPicture(
      semanticLabel: l10n.kitPicture,
      marks: _marks(piece, drawn),
      checked: {
        for (final MapEntry(:key, :value) in drawn.entries)
          if (_isSet(value) &&
              value != conflict?.heldBy &&
              kitPartOf(piece) != key)
            key,
      },
      labels: compact ? const {} : kitPartNames(l10n, drawn),
    );

    final none = PageButton(
      key: const Key('calibration-skip'),
      label: l10n.kitSetupNone,
      onPressed: notifier.skip,
    );
    final back = PageButton(
      key: const Key('calibration-back'),
      label: l10n.kitSetupBack,
      onPressed: pass.step == 0 ? null : notifier.back,
    );
    // Only once there is something to keep: before that it would only stop.
    final finish = pass.recorded.isEmpty
        ? null
        : PageButton(
            key: const Key('calibration-finish'),
            label: l10n.kitSetupFinish,
            onPressed: notifier.finish,
          );
    final again = FilledButton(
      key: const Key('calibration-strike-again'),
      onPressed: notifier.strikeAgain,
      child: Text(
        l10n.kitSetupHitAgain(asked.gender, asked.name),
        textAlign: TextAlign.center,
      ),
    );
    final mine = PageButton(
      key: const Key('calibration-reassign'),
      label: l10n.kitSetupIsMine(asked.gender, asked.name),
      size: ButtonSize.pageOther,
      onPressed: notifier.reassign,
    );
    final then = taken == null
        ? null
        : Text(
            l10n.kitSetupThenAgain(taken.gender, taken.name),
            textAlign: compact ? TextAlign.start : TextAlign.center,
            style: context.type.muted(compact ? TextSize.s14 : TextSize.s16),
          );

    return FullPage(
      title: l10n.kitSetupTitle,
      quietTitle: true,
      gap: context.byFormat(phone: 4, tablet: 10, desktop: 14),
      closes: true,
      leaveLabel: l10n.kitSetupLeave,
      onLeave: () {
        notifier.abandon();
        Navigator.of(context).maybePop();
      },
      actions: [
        Text(
          step,
          style: context.type.muted(
            compact ? TextSize.s14 : TextSize.s17,
            weight: FontWeight.w600,
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepBar(done: pass.step, total: pass.total, semanticLabel: step),
          Expanded(
            child: ButtonScale(
              size: taken == null ? ButtonSize.large : ButtonSize.page,
              child: compact
                  ? Row(
                      children: [
                        SizedBox(
                          width: 330,
                          child: _PhoneSide(
                            title: title,
                            text: text,
                            roomy: taken == null,
                            actions: taken == null
                                ? [
                                    none,
                                    Row(
                                      spacing: Gaps.md,
                                      children: [
                                        Expanded(child: back),
                                        Expanded(
                                          child: finish ?? const SizedBox(),
                                        ),
                                      ],
                                    ),
                                  ]
                                : [again, mine, ?then],
                          ),
                        ),
                        const SizedBox(width: Gaps.lg),
                        Expanded(child: _KitFrame(child: picture)),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: context.byFormat(
                            phone: 0,
                            tablet: 59,
                            desktop: 40,
                          ),
                        ),
                        FittedBox(fit: BoxFit.scaleDown, child: title),
                        const SizedBox(height: Gaps.sm),
                        text,
                        Expanded(child: _KitFrame(child: picture)),
                        SizedBox(
                          height: context.byFormat(
                            phone: 0,
                            tablet: 36,
                            desktop: 16,
                          ),
                        ),
                        if (taken == null) ...[
                          _ThreeActions(
                            left: back,
                            middle: none,
                            right: finish,
                          ),
                          SizedBox(
                            height: context.byFormat(
                              phone: 0,
                              tablet: 8,
                              desktop: 0,
                            ),
                          ),
                        ] else
                          _TwoActions(main: again, other: mine, note: then!),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isSet(String id) {
    final at = pass.pieces.indexOf(id);
    // A piece still to come in this pass is to set, whatever was known of it.
    if (at >= pass.index) return false;
    return pass.mapping.byPiece.containsKey(id);
  }

  Map<KitPart, KitMark> _marks(String piece, Map<KitPart, String> drawn) {
    final asked = kitPartOf(piece);
    final conflict = pass.conflict;
    final wrong = conflict == null ? null : kitPartOf(conflict.heldBy);
    return {
      for (final MapEntry(:key, :value) in drawn.entries)
        key: key == wrong
            ? KitMark.wrong
            : key == asked && conflict == null
            ? KitMark.lit
            : _isSet(value)
            ? KitMark.plain
            : pass.absent.contains(value) &&
                  pass.pieces.indexOf(value) < pass.index
            ? KitMark.absent
            : pass.pieces.contains(value)
            ? KitMark.waiting
            : KitMark.plain,
    };
  }
}

/// The kit at its drawn proportions, as large as the place allows.
class _KitFrame extends StatelessWidget {
  const _KitFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: context.metrics.compact
        ? Alignment.center
        : Alignment.bottomCenter,
    child: AspectRatio(
      aspectRatio: context.metrics.compact ? 470 / 300 : 880 / 512,
      child: child,
    ),
  );
}

class _PhoneSide extends StatelessWidget {
  const _PhoneSide({
    required this.title,
    required this.text,
    required this.actions,
    required this.roomy,
  });

  /// Sets the actions apart, when the title is short.
  final bool roomy;
  final Widget title;
  final Widget text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: roomy ? 30 : 14),
            title,
            const SizedBox(height: Gaps.sm),
            text,
            SizedBox(height: roomy ? 74 : Gaps.xl),
            for (final action in actions) ...[
              action,
              SizedBox(height: roomy ? Gaps.md : 10),
            ],
          ],
        ),
      ),
    ),
  );
}

class _ThreeActions extends StatelessWidget {
  const _ThreeActions({required this.left, required this.middle, this.right});

  final Widget left;
  final Widget middle;
  final Widget? right;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 200, child: left),
        ),
      ),
      SizedBox(width: 300, child: middle),
      Expanded(
        child: Align(
          alignment: Alignment.centerRight,
          child: SizedBox(width: 200, child: right),
        ),
      ),
    ],
  );
}

class _TwoActions extends StatelessWidget {
  const _TwoActions({
    required this.main,
    required this.other,
    required this.note,
  });

  final Widget main;
  final Widget other;
  final Widget note;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 32,
    children: [
      Flexible(child: SizedBox(width: 380, child: main)),
      Flexible(
        child: SizedBox(
          width: 380,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Gaps.md,
            children: [other, note],
          ),
        ),
      ),
    ],
  );
}

/// What is set: the picture answers the strokes, the list learns a piece again.
class _Kit extends ConsumerWidget {
  const _Kit({required this.forPiece});

  final bool forPiece;

  /// The pieces the loaded score is played on, [asked]. Without one, the drawn kit
  /// and whatever else this device was taught.
  static List<String> rowsOf(List<String> asked, DrumInputMapping mapping) {
    if (asked.isNotEmpty) return asked;
    final known = {...mapping.byPiece.keys, ...mapping.absent};
    final drawn = drawnKitPieces([mapping.byPiece.keys]);
    return [
      for (final id in kCalibrationPieceOrder)
        if (drawn.containsValue(id) || known.contains(id)) id,
      for (final id in known)
        if (!kCalibrationPieceOrder.contains(id)) id,
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final mapping = ref.watch(activeDrumMappingProvider);
    final calibration = ref.read(drumCalibrationProvider.notifier);
    // `read`: this page covers the player, so its score cannot change below.
    final asked = forPiece
        ? ref.read(playerProvider).calibrationTargets
        : const <String>[];
    final rows = rowsOf(asked, mapping);
    final missing = [
      for (final id in rows)
        if (!mapping.byPiece.containsKey(id) && !mapping.absent.contains(id))
          id,
    ];
    final done = rows.where(mapping.byPiece.containsKey).length;
    final untouched = missing.length == rows.length;
    final gap = compact ? 10.0 : 16.0;
    void all() => forPiece
        ? calibration.start()
        : calibration.learn(kCalibrationPieceOrder);

    return FullPage(
      title: l10n.kitTitle,
      info: asked.isEmpty
          ? l10n.kitCount(done, rows.length)
          : l10n.kitCountForPiece(done, rows.length),
      actions: [
        if (!untouched)
          ButtonScale(
            size: ButtonSize.medium,
            child: TextButton(
              key: const Key('calibration-start'),
              onPressed: all,
              child: Text(l10n.kitRestart),
            ),
          ),
      ],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Align(
                    child: AspectRatio(
                      aspectRatio: 1.68,
                      child: _AnsweringKit(
                        rows: rows,
                        mapping: mapping,
                        forPiece: asked.isNotEmpty,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: gap),
                _TryHint(compact ? l10n.kitTryHintShort : l10n.kitTryHint),
                if (!compact) const SizedBox(height: Gaps.sm),
              ],
            ),
          ),
          SizedBox(width: compact ? 20 : 36),
          SizedBox(
            width: compact ? 350 : FullPage.sideOf(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: FadedBottom(
                            height: _Rows.fadeOf(context),
                            child: _Rows(rows: rows, mapping: mapping),
                          ),
                        ),
                        if (compact) const Divider(height: 1),
                        Padding(
                          padding: EdgeInsets.all(compact ? 0 : Gaps.md),
                          child: ButtonScale(
                            size: ButtonSize.medium,
                            child: SizedBox(
                              height: compact ? 44 : null,
                              child: TextButton(
                                key: const Key('calibration-open-monitor'),
                                onPressed: () =>
                                    openMidiMonitor(context, drums: true),
                                child: Text(l10n.kitSeeStrokes),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (missing.isNotEmpty) ...[
                  SizedBox(height: gap),
                  ButtonScale(
                    size: ButtonSize.page,
                    child: untouched
                        ? FilledButton(
                            key: const Key('calibration-start'),
                            onPressed: all,
                            child: Text(l10n.kitSetUp),
                          )
                        : FilledButton(
                            key: const Key('calibration-start-missing'),
                            onPressed: () => asked.isEmpty
                                ? calibration.learn(missing)
                                : calibration.startMissing(),
                            child: Text(l10n.kitSetMissing(missing.length)),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TryHint extends StatelessWidget {
  const _TryHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Material(
      color: context.tokens.surface,
      shape: const StadiumBorder(),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: Gaps.xl,
          vertical: compact ? 10 : 16,
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: context.type.text(
            compact ? TextSize.s14 : TextSize.s18,
            weight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// The picture of the kit, whose pieces light up when they are struck.
class _AnsweringKit extends ConsumerWidget {
  const _AnsweringKit({
    required this.rows,
    required this.mapping,
    required this.forPiece,
  });

  final List<String> rows;
  final DrumInputMapping mapping;

  /// Whether what is not in [rows] is barely drawn.
  final bool forPiece;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final struck = ref.watch(struckPieceProvider);
    final lit = struck == null ? null : kitPartOf(struck);
    final drawn = drawnKitPieces([
      rows.where(mapping.byPiece.containsKey),
      rows,
    ]);
    // The piece that speaks for each part: a score may ask for the pedal alone.
    final pieces = {
      for (final MapEntry(:key, :value) in drawn.entries)
        key: rows.contains(value)
            ? value
            : rows.where((id) => kitPartOf(id) == key).firstOrNull,
    };
    KitMark mark(KitPart part) {
      final id = pieces[part];
      if (part == lit) return KitMark.lit;
      if (id == null) return forPiece ? KitMark.faint : KitMark.plain;
      if (mapping.byPiece.containsKey(id)) return KitMark.plain;
      return mapping.absent.contains(id) ? KitMark.absent : KitMark.waiting;
    }

    return KitPicture(
      semanticLabel: struck == null
          ? l10n.kitPicture
          : l10n.kitPictureLit(kitPieceLabelOf(l10n, struck)),
      labels: context.metrics.compact ? const {} : kitPartNames(l10n, drawn),
      checked: {
        for (final MapEntry(:key, :value) in pieces.entries)
          if (mapping.byPiece.containsKey(value)) key,
      },
      marks: {for (final part in drawn.keys) part: mark(part)},
    );
  }
}

class _Rows extends ConsumerWidget {
  const _Rows({required this.rows, required this.mapping});

  final List<String> rows;
  final DrumInputMapping mapping;

  /// How far the bottom of the list fades: its last row stops above it.
  static double fadeOf(BuildContext context) =>
      context.metrics.compact ? 28 : 56;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    return ListView.separated(
      key: const Key('calibration-mapping-list'),
      padding: EdgeInsets.only(
        top: compact ? 0 : Gaps.sm,
        bottom: fadeOf(context),
      ),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (context, i) {
        final id = rows[i];
        final name = kitPieceLabelOf(l10n, id);
        final (state, color) = mapping.byPiece.containsKey(id)
            ? (
                l10n.kitPieceSet(kitPieceInSentence(l10n, id).gender),
                tokens.success,
              )
            : mapping.absent.contains(id)
            ? (l10n.kitPieceAbsent, tokens.mutedText)
            : (l10n.kitPieceToSet, tokens.accent);
        return Semantics(
          button: true,
          label: l10n.kitPieceAgain(name, state),
          excludeSemantics: true,
          onTap: () => ref.read(drumCalibrationProvider.notifier).learn([id]),
          child: InkWell(
            key: Key('calibration-row-$id'),
            onTap: () => ref.read(drumCalibrationProvider.notifier).learn([id]),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: context.byFormat(phone: 48, tablet: 70, desktop: 62),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
                child: Row(
                  children: [
                    KitPieceIcon(kitPieceShapeOf(id)),
                    SizedBox(width: compact ? 17 : 26),
                    Expanded(
                      child: Text(
                        name,
                        style: context.type.text(
                          compact ? TextSize.s15 : TextSize.s18,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: Gaps.sm),
                    Text(
                      state,
                      style: context.type.text(
                        compact ? TextSize.s13 : TextSize.s16,
                        weight: color == tokens.accent
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: Gaps.sm),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
