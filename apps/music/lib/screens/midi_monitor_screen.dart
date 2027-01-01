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
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/cards.dart';
import '../components/full_page.dart';
import '../components/kit_picture.dart';
import '../components/kit_piece_icon.dart';
import '../components/note_views.dart';
import '../components/outcome_page.dart';
import '../components/outlined_panel.dart';
import '../components/strength_bar.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/acoustic_input_access.dart';
import '../state/drum_input_mapping_notifier.dart';
import '../state/drum_kit.dart';
import '../state/midi_monitor.dart';
import '../state/midi_monitor_notifier.dart';
import '../state/note_label.dart';
import '../state/player_input_source.dart';
import '../state/player_notifier.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/keep_screen_awake.dart';
import '../widgets/kit_parts.dart';
import '../widgets/kit_piece_labels.dart';
import '../widgets/plug_advice.dart';
import '../widgets/reading_aid.dart' show namingConventionOf;
import 'drum_calibration_screen.dart';
import 'microphone_setup_screen.dart';
import 'open_area.dart';

/// Opens the live notes (change: add-drum-input-calibration). [drums] says that
/// the player comes from their kit, whatever the loaded score. [onPlay] is
/// called when the microphone was set up from here and the player chose to play.
///
/// A page of its own rather than a section of the settings: the settings pause
/// the session, and this page is there to watch what arrives.
Future<void> openMidiMonitor(
  BuildContext context, {
  bool drums = false,
  ValueChanged<MicrophonePlay>? onPlay,
}) => pushFullScreen(context, MidiMonitorScreen(drums: drums, onPlay: onPlay));

/// What the app receives from the instrument, and what it makes of it.
///
/// It shows a stroke the app cannot place, which otherwise lights nothing and
/// scores nothing without a word. It changes nothing.
///
/// Drawings: `Refonte-direct-*`, `Refonte-batterie-direct-*`.
class MidiMonitorScreen extends ConsumerWidget {
  const MidiMonitorScreen({super.key, this.drums = false, this.onPlay});

  final bool drums;
  final ValueChanged<MicrophonePlay>? onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asDrums =
        drums || ref.watch(playerProvider.select((p) => p.isPercussion));
    // Watched from the instrument, never touched (change:
    // keep-play-surfaces-awake).
    return KeepScreenAwake(
      child: RedesignTheme(
        child: _Live(drums: asDrums, fromKit: drums, onPlay: onPlay),
      ),
    );
  }
}

class _Live extends ConsumerWidget {
  const _Live({required this.drums, required this.fromKit, this.onPlay});

  final bool drums;
  final bool fromKit;
  final ValueChanged<MicrophonePlay>? onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final connected = ref.watch(playerProvider.select((p) => p.midiConnected));
    final notes = playedNotes(ref.watch(midiMonitorProvider(drums: drums)));
    final compact = context.metrics.compact;
    if (!connected) return _NoInstrument(drums: drums, onPlay: onPlay);

    return FullPage(
      title: drums ? l10n.liveStrokesTitle : l10n.liveNotesTitle,
      actions: [
        _Status(connected: true, drums: drums),
        SizedBox(width: compact ? 13 : 18),
        ButtonScale(
          size: ButtonSize.medium,
          child: TextButton(
            key: const Key('midi-monitor-clear'),
            onPressed: () =>
                ref.read(midiMonitorProvider(drums: drums).notifier).clear(),
            child: Text(l10n.liveClear),
          ),
        ),
      ],
      footer: drums ? null : _Keys(notes: notes),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: drums
                ? _Stroke(last: notes.firstOrNull?.entry, fromKit: fromKit)
                : PaperSurface(child: _Note(last: notes.firstOrNull?.entry)),
          ),
          SizedBox(width: compact ? 14 : 28),
          SizedBox(
            width: FullPage.sideOf(context),
            child: notes.isEmpty
                ? _Nothing(drums: drums)
                : _Latest(notes: notes, drums: drums),
          ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.connected, required this.drums});

  final bool connected;
  final bool drums;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Gaps.sm,
      children: [
        Icon(
          Icons.circle,
          size: 12,
          color: connected ? tokens.success : tokens.leftHand,
        ),
        Text(
          drums
              ? (connected ? l10n.liveKitOn : l10n.liveKitOff)
              : (connected ? l10n.liveKeyboardOn : l10n.liveKeyboardOff),
          style: context.type.muted(
            context.metrics.compact ? TextSize.s14 : TextSize.s17,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _NoInstrument extends ConsumerWidget {
  const _NoInstrument({required this.drums, this.onPlay});

  final bool drums;
  final ValueChanged<MicrophonePlay>? onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // The microphone hears a piano only, and only for those who may use it.
    final mic = !drums && ref.watch(acousticInputEnabledProvider);
    return FullPage(
      title: drums ? l10n.liveStrokesTitle : l10n.liveNotesTitle,
      actions: [_Status(connected: false, drums: drums)],
      child: OutcomePage(
        key: const Key('midi-monitor-no-device'),
        title: drums ? l10n.livePlugKit : l10n.livePlugKeyboard,
        text: drums ? l10n.livePlugKitText : l10n.livePlugKeyboardText,
        main: (
          label: l10n.livePlayOnScreen,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        other: mic
            ? (
                label: l10n.liveUseMic,
                onPressed: () async {
                  ref
                      .read(storedInputSourceProvider.notifier)
                      .select(PlayerInputSource.microphone);
                  final play = await openMicrophoneSetup(
                    context,
                    replace: true,
                  );
                  if (play != null) onPlay?.call(play);
                },
              )
            : null,
        child: AdviceCards(plugAdvice(l10n, drums: drums)),
      ),
    );
  }
}

/// What to check when the instrument is there but nothing arrives.
class _WhatToCheck extends StatelessWidget {
  const _WhatToCheck({required this.drums});

  final bool drums;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FullPage(
      title: drums ? l10n.liveStrokesTitle : l10n.liveNotesTitle,
      child: OutcomePage(
        key: const Key('midi-monitor-advice'),
        title: l10n.liveNothingText,
        text: l10n.micNotHeardText,
        child: AdviceCards(plugAdvice(l10n, drums: drums)),
      ),
    );
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing({required this.drums});

  final bool drums;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return OutlinedPanel(
      key: const Key('midi-monitor-empty'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.liveNothing,
            textAlign: TextAlign.center,
            style: context.type.title(
              compact ? TitleSize.s18 : TitleSize.s26,
              weight: FontWeight.w700,
            ),
          ),
          SizedBox(height: compact ? 6 : 10),
          Text(
            l10n.liveNothingText,
            textAlign: TextAlign.center,
            style: context.type.muted(compact ? TextSize.s15 : TextSize.s18),
          ),
          SizedBox(height: compact ? 14 : 31),
          ButtonScale(
            size: ButtonSize.medium,
            child: ElevatedButton(
              key: const Key('midi-monitor-check'),
              style: ButtonStyle(
                minimumSize: WidgetStatePropertyAll(
                  Size(compact ? 180 : 220, compact ? 44 : 52),
                ),
              ),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RedesignTheme(child: _WhatToCheck(drums: drums)),
                ),
              ),
              child: Text(l10n.liveWhatToCheck),
            ),
          ),
          if (!compact) const SizedBox(height: 17),
        ],
      ),
    );
  }
}

String _strength(AppLocalizations l10n, int velocity) => switch (velocity) {
  > 100 => l10n.liveVeryStrong,
  > 75 => l10n.liveStrong,
  > 45 => l10n.liveMedium,
  _ => l10n.liveVerySoft,
};

String _octaveName(BuildContext context, int pitch) {
  final naming = namingConventionOf(context);
  final name = noteNameFor(
    pitch: pitch,
  ).label(solfege: naming.solfege, frenchRe: naming.frenchRe);
  return '$name ${pitch ~/ 12 - 1}';
}

/// The last note, by its name, its strength and its place on the staff.
class _Note extends StatelessWidget {
  const _Note({required this.last});

  final MidiMonitorEntry? last;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final type = context.type;
    final last = this.last;
    if (last == null) {
      return Row(
        children: [
          Expanded(
            flex: 36,
            child: GrandStaff(semanticLabel: l10n.livePlayANote),
          ),
          Expanded(
            flex: 64,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      l10n.livePlayANote,
                      style: type.title(
                        compact ? TitleSize.s36 : TitleSize.s68,
                      ),
                    ),
                  ),
                  Text(
                    l10n.livePlayANoteText,
                    style: type.muted(compact ? TextSize.s16 : TextSize.s20),
                  ),
                  SizedBox(height: compact ? 6 : 14),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final naming = namingConventionOf(context);
    final name = noteNameFor(pitch: last.pitch);
    final octave = last.pitch ~/ 12 - 1;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          // Its drawn part of the paper, in a narrower window too.
          width: compact ? 200 : FullPage.sideOf(context) * 6 / 7,
          child: Padding(
            padding: EdgeInsets.only(
              left: compact ? 22 : 46,
              bottom: compact ? 14 : 36,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            name.label(
                              solfege: naming.solfege,
                              frenchRe: naming.frenchRe,
                            ),
                            key: const Key('midi-monitor-last'),
                            style: type.title(
                              compact ? TitleSize.s96 : TitleSize.s200,
                              color: context.tokens.rightHand,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: context.byFormat(
                          phone: 13,
                          tablet: 45,
                          desktop: 28,
                        ),
                      ),
                      Text(
                        _strength(l10n, last.velocity),
                        style: type.title(
                          compact ? TitleSize.s20 : TitleSize.s30,
                          weight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: compact ? 4 : 9),
                      SizedBox(
                        width: compact ? 130 : 250,
                        child: StrengthBar(
                          velocity: last.velocity,
                          color: context.tokens.rightHand,
                          track: context.tokens.line,
                          height: compact ? 8 : 12,
                        ),
                      ),
                      // The drawings set it above the middle of a large paper.
                      SizedBox(
                        height: context.byFormat(
                          phone: 0,
                          tablet: 60,
                          desktop: 60,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  l10n.liveNoteDetail(
                    last.pitch,
                    last.velocity,
                    last.channel + 1,
                  ),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: type.muted(compact ? TextSize.s13 : TextSize.s17),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: GrandStaff(
            semanticLabel: _octaveName(context, last.pitch),
            note: (step: octave * 7 + name.degree, alter: name.alter),
          ),
        ),
      ],
    );
  }
}

class _Keys extends StatelessWidget {
  const _Keys({required this.notes});

  final List<PlayedNote> notes;

  @override
  Widget build(BuildContext context) {
    final naming = namingConventionOf(context);
    final last = notes.firstOrNull?.entry.pitch;
    final held = {
      // The last one stays lit after its release, with its name above.
      ?last,
      for (final n in notes)
        if (n.held) n.entry.pitch,
    };
    return FullKeyboard(
      semanticLabel: held.isEmpty
          ? AppLocalizations.of(context).liveNothing
          : held.map((p) => _octaveName(context, p)).join(', '),
      held: held,
      recent: {for (final n in notes.skip(1).take(2)) n.entry.pitch},
      labels: {
        for (var c = 24; c <= 108; c += 12)
          c: context.metrics.compact
              ? '${c ~/ 12 - 1}'
              : octaveMarkerLabel(
                  c,
                  solfege: naming.solfege,
                  frenchRe: naming.frenchRe,
                ),
      },
    );
  }
}

/// The last stroke, by its piece, lit on the kit.
class _Stroke extends ConsumerWidget {
  const _Stroke({required this.last, required this.fromKit});

  final MidiMonitorEntry? last;
  final bool fromKit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final type = context.type;
    final last = this.last;
    final unknown = last?.resolution == MidiResolution.outsideTheMap;
    final piece = last == null || unknown
        ? null
        : drumPieceIdOf(last.mappedPitch);
    final part = piece == null ? null : kitPartOf(piece);
    final set = ref.watch(activeDrumMappingProvider).byPiece.keys;
    final name = piece == null ? null : kitPieceLabelOf(l10n, piece);
    final align = compact ? TextAlign.start : TextAlign.center;
    final detail = last == null
        ? null
        : l10n.livePadDetail(last.pitch, last.velocity, last.channel + 1);

    Text title(String text, {Color? color, TitleSize? size}) => Text(
      text,
      key: const Key('midi-monitor-last'),
      textAlign: align,
      style: type.title(
        size ??
            context.byFormat(
              phone: TitleSize.s34,
              tablet: TitleSize.s80,
              desktop: TitleSize.s72,
            ),
        color: color,
        height: size != null
            ? 1.4
            : compact
            ? 1.3
            : 1.2,
      ),
    );
    Text small(String text) => Text(
      text,
      textAlign: align,
      style: type.muted(compact ? TextSize.s14 : TextSize.s18),
    );

    final setUp = ButtonScale(
      size: ButtonSize.page,
      child: FilledButton.icon(
        key: const Key('midi-monitor-set-up'),
        onPressed: () => fromKit
            ? Navigator.of(context).maybePop()
            : openDrumCalibration(context),
        icon: const Icon(Icons.tune),
        label: Text(l10n.kitSetUp),
      ),
    );
    final kit = Expanded(
      child: Align(
        alignment: Alignment.topCenter,
        child: _KitRoom(
          child: KitPicture(
            semanticLabel: name == null
                ? l10n.kitPicture
                : l10n.kitPictureLit(name),
            marks: {
              for (final p in KitPart.values)
                p: p == part ? KitMark.lit : KitMark.plain,
            },
            labels: compact
                ? const {}
                : kitPartNames(
                    l10n,
                    drawnKitPieces([
                      [?piece],
                      set,
                    ]),
                  ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: compact
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        if (unknown) ...[
          SizedBox(
            height: context.byFormat(phone: Gaps.md, tablet: 6, desktop: 0),
          ),
          title(
            l10n.liveUnknownPad,
            color: context.tokens.error,
            size: context.byFormat(
              phone: TitleSize.s38,
              tablet: TitleSize.s68,
              desktop: TitleSize.s60,
            ),
          ),
          Expanded(
            flex: compact ? 1 : 0,
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 660),
                child: Column(
                  crossAxisAlignment: compact
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    Text(
                      l10n.liveUnknownPadText,
                      textAlign: align,
                      style: type.text(
                        compact ? TextSize.s17 : TextSize.s20,
                        height: 1.42,
                      ),
                    ),
                    SizedBox(height: compact ? 20 : 16),
                    small(detail!),
                  ],
                ),
              ),
            ),
          ),
          if (!compact) kit,
          const SizedBox(height: Gaps.lg),
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: compact ? 260 : 320),
            child: setUp,
          ),
        ] else ...[
          if (!compact)
            SizedBox(height: context.byFormat(phone: 0, tablet: 6, desktop: 0)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: title(
              name ?? l10n.liveHitAPad,
              color: name == null ? null : context.tokens.rightHand,
            ),
          ),
          small(
            detail == null
                ? l10n.liveHitAPadText
                : '${_strength(l10n, last!.velocity)} · '
                      '${detail.replaceRange(0, 1, detail[0].toLowerCase())}',
          ),
          SizedBox(height: compact ? 8 : 32),
          kit,
        ],
      ],
    );
  }
}

/// The room of the kit on the page. On a phone it keeps its proportions;
/// elsewhere the stands reach the bottom, as long as every drum is whole.
class _KitRoom extends StatelessWidget {
  const _KitRoom({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.metrics.compact) {
      return AspectRatio(aspectRatio: 1 / .6, child: child);
    }
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        width: math.min(box.maxWidth, box.maxHeight / .6),
        height: box.maxHeight,
        child: child,
      ),
    );
  }
}

class _Latest extends StatelessWidget {
  const _Latest({required this.notes, required this.drums});

  final List<PlayedNote> notes;
  final bool drums;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final line = context.byFormat<double>(phone: 4, tablet: 1, desktop: 4);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 16 : 24,
              compact ? 9 : 22,
              compact ? 16 : 24,
              compact ? 4 : 12,
            ),
            child: Semantics(
              header: true,
              child: Text(
                drums ? l10n.liveLatestStrokes : l10n.liveLatestNotes,
                style: context.type.title(
                  compact ? TitleSize.s15 : TitleSize.s20,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              key: const Key('midi-monitor-list'),
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10),
              itemCount: notes.length,
              separatorBuilder: (_, i) => i == 0
                  ? SizedBox(height: line)
                  : Divider(
                      height: line,
                      indent: compact ? 10 : 14,
                      endIndent: compact ? 10 : 14,
                    ),
              itemBuilder: (_, i) => drums
                  ? _StrokeRow(notes[i].entry, first: i == 0)
                  : _NoteRow(notes[i], first: i == 0),
            ),
          ),
        ],
      ),
    );
  }
}

/// A row of the list; the newest stands out.
class _RowFrame extends StatelessWidget {
  const _RowFrame({
    super.key,
    required this.first,
    required this.velocity,
    required this.color,
    required this.children,
  });

  final bool first;
  final int velocity;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    return Material(
      color: first ? tokens.raised : tokens.surface,
      borderRadius: BorderRadius.circular(compact ? 12 : 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: context.byFormat(phone: 53, tablet: 66, desktop: 62),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
          child: Row(
            children: [
              ...children,
              SizedBox(width: compact ? 16 : 20),
              SizedBox(
                width: compact ? 64 : 94,
                child: StrengthBar(
                  velocity: velocity,
                  color: color,
                  track: first ? tokens.line : null,
                  semanticLabel: _strength(
                    AppLocalizations.of(context),
                    velocity,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow(this.note, {required this.first});

  final PlayedNote note;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final (:entry, :held) = note;
    return _RowFrame(
      key: ValueKey('midi-monitor-row-${entry.seq}'),
      first: first,
      velocity: entry.velocity,
      color: held ? tokens.rightHand : tokens.mutedText,
      children: [
        Expanded(
          child: Text(
            _octaveName(context, entry.pitch),
            style: context.type.title(
              compact ? TitleSize.s17 : TitleSize.s22,
              weight: FontWeight.w700,
              color: held ? tokens.rightHand : null,
            ),
          ),
        ),
        Text(
          held ? l10n.liveHeld : _strength(l10n, entry.velocity),
          style: context.type.text(
            compact ? TextSize.s13 : TextSize.s16,
            weight: held ? FontWeight.w700 : FontWeight.w500,
            color: held ? tokens.rightHand : tokens.mutedText,
          ),
        ),
      ],
    );
  }
}

class _StrokeRow extends ConsumerWidget {
  const _StrokeRow(this.entry, {required this.first});

  final MidiMonitorEntry entry;
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final unknown = entry.resolution == MidiResolution.outsideTheMap;
    // Only a loaded drum score can leave a piece out.
    final aside =
        entry.resolution == MidiResolution.outsideThisKit &&
        ref.watch(playerProvider.select((p) => p.isPercussion));
    final piece = unknown ? null : drumPieceIdOf(entry.mappedPitch);
    return _RowFrame(
      key: ValueKey('midi-monitor-row-${entry.seq}'),
      first: first,
      velocity: entry.velocity,
      color: unknown
          ? tokens.error
          : first
          ? tokens.rightHand
          : tokens.mutedText,
      children: [
        KitPieceIcon(piece == null ? null : kitPieceShapeOf(piece)),
        SizedBox(width: compact ? 10 : 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                piece == null
                    ? l10n.liveUnknownPad
                    : kitPieceLabelOf(l10n, piece),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.text(
                  compact ? TextSize.s15 : TextSize.s18,
                  weight: FontWeight.w600,
                  color: unknown
                      ? tokens.error
                      : aside
                      ? tokens.mutedText
                      : null,
                ),
              ),
              Text(
                aside
                    ? l10n.liveNotInPiece
                    : entry.wasTranslated
                    ? l10n.livePadYours(entry.pitch)
                    : l10n.livePad(entry.pitch),
                key: entry.wasTranslated
                    ? const Key('midi-monitor-translated')
                    : null,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.muted(
                  compact ? TextSize.s12 : TextSize.s15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
