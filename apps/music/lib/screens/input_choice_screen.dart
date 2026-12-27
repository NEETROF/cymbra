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
import '../components/input_card.dart';
import '../components/message_dialog.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/audio_capture_service.dart';
import '../src/rust/api/audio_input.dart' show InputRouteKind;
import '../state/input_calibration_notifier.dart';
import '../state/player_input_source.dart';
import '../state/player_notifier.dart';
import '../state/selected_audio_input.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/input_calibration_section.dart';

/// Opens the choice between a cable and the microphone. The answer applies at
/// once; the result says whether the player goes on to the list of keyboards.
Future<bool> openInputChoice(BuildContext context) async =>
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const RedesignTheme(child: InputChoiceScreen()),
      ),
    ) ??
    false;

/// How the app hears a piano: by a cable, or by the microphone.
///
/// Drawings: `Refonte-micro-choix-*`.
class InputChoiceScreen extends ConsumerWidget {
  const InputChoiceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final source = ref.watch(storedInputSourceProvider);
    final microphone = source == PlayerInputSource.microphone;
    final device = ref.watch(playerProvider.select((d) => d.connectedDevice));
    final measured = ref.watch(measuredInputOffsetMsProvider);
    final choose = ref.read(storedInputSourceProvider.notifier).select;
    final cards = [
      InputCard(
        key: const Key('input-cable'),
        microphone: false,
        title: l10n.inputCableTitle,
        kind: l10n.inputCableKind,
        text: compact ? l10n.inputCableBodyShort : l10n.inputCableBody,
        status: device ?? l10n.inputPianoNone,
        selected: !microphone,
        onTap: () => choose(PlayerInputSource.midi),
      ),
      InputCard(
        key: const Key('input-microphone'),
        microphone: true,
        title: l10n.inputMicTitle,
        kind: l10n.inputMicKind,
        text: compact ? l10n.inputMicBodyShort : l10n.inputMicBody,
        status: measured == null
            ? l10n.inputMicToMeasure
            : l10n.inputMicMeasured(measured.round()),
        selected: microphone,
        onTap: () => choose(PlayerInputSource.microphone),
      ),
    ];
    return _QuestionPage(
      question: l10n.inputChoiceQuestion,
      action: FilledButton(
        key: const Key('input-continue'),
        onPressed: () => microphone
            ? _setUpMicrophone(context, ref)
            : Navigator.of(context).pop(true),
        child: Text(microphone ? l10n.inputMicSet : l10n.inputCableSet),
      ),
      note: microphone ? l10n.inputMicPermission : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: compact ? 16 : 28,
        children: [for (final card in cards) Expanded(child: card)],
      ),
    );
  }

  /// A computer has several microphones to choose from first.
  void _setUpMicrophone(BuildContext context, WidgetRef ref) {
    if (ref.read(selectedAudioInputProvider).supportsSelection) {
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => const RedesignTheme(child: MicrophoneChoiceScreen()),
        ),
      );
    } else {
      showMicrophoneMeasure(context);
    }
  }
}

/// Which microphone of the computer the app listens to.
///
/// Drawings: `Refonte-micro-entree-*`.
class MicrophoneChoiceScreen extends ConsumerStatefulWidget {
  const MicrophoneChoiceScreen({super.key});

  @override
  ConsumerState<MicrophoneChoiceScreen> createState() =>
      _MicrophoneChoiceScreenState();
}

class _MicrophoneChoiceScreenState
    extends ConsumerState<MicrophoneChoiceScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(selectedAudioInputProvider.notifier).refreshInputs();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(selectedAudioInputProvider);
    // Without a choice, the one the system gives, once it has said which.
    final inUse =
        state.inputs.where((i) => i.name == state.selected).firstOrNull?.name ??
        ref.watch(inputCalibrationProvider.select((s) => s.route?.name)) ??
        state.inputs
            .where((i) => i.kind == InputRouteKind.builtin)
            .firstOrNull
            ?.name;
    return _QuestionPage(
      question: l10n.inputMicQuestion,
      text: l10n.inputMicNearest,
      action: FilledButton(
        key: const Key('measure-microphone'),
        onPressed: () => showMicrophoneMeasure(context),
        child: Text(l10n.inputMicMeasure),
      ),
      child: Center(
        child: SizedBox(
          width: 900,
          child: ListView.separated(
            itemCount: state.inputs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (_, index) => _card(l10n, state.inputs[index], inUse),
          ),
        ),
      ),
    );
  }

  Widget _card(AppLocalizations l10n, CaptureRoute input, String? inUse) {
    final wireless = input.refusedBluetooth;
    final (icon, title, detail) = switch (input.kind) {
      _ when wireless => (
        Icons.headphones_rounded,
        l10n.inputMicWireless,
        l10n.inputMicTooSlow,
      ),
      InputRouteKind.builtin => (
        Icons.mic_rounded,
        l10n.inputMicBuiltin,
        l10n.inputMicAdvised,
      ),
      InputRouteKind.usb => (Icons.usb, l10n.inputMicUsb, input.name),
      InputRouteKind.wired => (
        Icons.mic_rounded,
        l10n.inputRouteKindWired,
        input.name,
      ),
      _ => (Icons.mic_rounded, l10n.inputRouteKindOther, input.name),
    };
    return MicrophoneCard(
      key: Key('microphone-${input.name}'),
      icon: icon,
      title: title,
      detail: detail,
      selected: input.name == inUse,
      onTap: wireless
          ? null
          : () => ref
                .read(selectedAudioInputProvider.notifier)
                .select(input.name),
    );
  }
}

/// Measures the delay of the microphone. Shows today's section until the drawn
/// screens replace it (change: restyle-music-app, microphone screens).
Future<void> showMicrophoneMeasure(BuildContext context) =>
    showCymbraDialog<void>(
      context,
      builder: (_) => RedesignTheme(
        child: Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: const SingleChildScrollView(
              padding: EdgeInsets.all(Gaps.xxl),
              child: InputCalibrationSection(),
            ),
          ),
        ),
      ),
    );

/// A page that asks one question, with the way on under the answers.
class _QuestionPage extends StatelessWidget {
  const _QuestionPage({
    required this.question,
    this.text,
    required this.child,
    required this.action,
    this.note,
  });

  final String question;
  final String? text;
  final Widget child;
  final Widget action;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final title = Semantics(
      header: true,
      child: Text(
        question,
        textAlign: compact ? TextAlign.start : TextAlign.center,
        style: context.type.title(compact ? TitleSize.s30 : TitleSize.s60),
      ),
    );
    final note = switch (this.note) {
      final note? => Text(note, style: context.type.muted(TextSize.s15)),
      null => const SizedBox.shrink(),
    };
    final big = ButtonScale(size: ButtonSize.large, child: action);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 2 : 34,
                compact ? 6 : 20,
                34,
                0,
              ),
              child: Row(
                spacing: compact ? 6 : 18,
                children: [
                  IconButton(
                    key: const Key('input-back'),
                    tooltip: l10n.playSettingsBack,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  Text(
                    l10n.inputChoiceTitle,
                    style: context.type.title(
                      compact ? TitleSize.s16 : TitleSize.s20,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: compact ? 8 : 52),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 48),
              child: title,
            ),
            if (text case final text?)
              Padding(
                padding: const EdgeInsets.only(top: Gaps.sm),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: context.type.muted(TextSize.s20),
                ),
              ),
            SizedBox(height: compact ? 9 : 32),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 48),
                child: child,
              ),
            ),
            if (compact)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 14),
                child: Row(
                  children: [
                    Expanded(child: note),
                    SizedBox(width: 300, child: big),
                  ],
                ),
              )
            else ...[
              const SizedBox(height: 32),
              Center(child: SizedBox(width: 380, child: big)),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 12),
                child: Center(child: SizedBox(height: 21, child: note)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
