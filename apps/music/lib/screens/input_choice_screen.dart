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
import '../components/device_row.dart';
import '../components/full_page.dart';
import '../components/input_card.dart';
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
import 'microphone_setup_screen.dart';

/// What follows the choice of an input: the list of keyboards, or playing at
/// once with the microphone that was just set up.
enum InputChoice { cable, playFree, playWaiting }

/// Opens the choice between a cable and the microphone. The input applies at
/// once; null when the player only came back.
Future<InputChoice?> openInputChoice(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<InputChoice>(
      MaterialPageRoute(
        builder: (_) => const RedesignTheme(child: InputChoiceScreen()),
      ),
    );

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
            : Navigator.of(context).pop(InputChoice.cable),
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
  Future<void> _setUpMicrophone(BuildContext context, WidgetRef ref) async {
    final several = ref.read(selectedAudioInputProvider).supportsSelection;
    final play = await (several
        ? Navigator.of(context).push<MicrophonePlay>(
            MaterialPageRoute(
              builder: (_) =>
                  const RedesignTheme(child: MicrophoneChoiceScreen()),
            ),
          )
        : openMicrophoneSetup(context));
    if (play == null || !context.mounted) return;
    Navigator.of(context).pop(switch (play) {
      MicrophonePlay.free => InputChoice.playFree,
      MicrophonePlay.waiting => InputChoice.playWaiting,
    });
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
        onPressed: _measure,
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

  Future<void> _measure() async {
    final play = await openMicrophoneSetup(context);
    if (play != null && mounted) Navigator.of(context).pop(play);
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
    return DeviceRow(
      key: Key('microphone-${input.name}'),
      icon: icon,
      name: title,
      note: detail,
      selected: input.name == inUse,
      onTap: wireless
          ? null
          : () => ref
                .read(selectedAudioInputProvider.notifier)
                .select(input.name),
    );
  }
}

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
        style: context.type.title(
          compact
              ? TitleSize.s30
              : text == null
              ? TitleSize.s60
              : TitleSize.s56,
        ),
      ),
    );
    final note = switch (this.note) {
      final note? => Text(note, style: context.type.muted(TextSize.s15)),
      null => const SizedBox.shrink(),
    };
    final big = ButtonScale(size: ButtonSize.page, child: action);
    return FullPage(
      title: l10n.inputChoiceTitle,
      quietTitle: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: compact ? 4 : 30),
          title,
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
          Expanded(child: child),
          if (compact)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  Expanded(child: note),
                  SizedBox(width: 300, child: big),
                ],
              ),
            )
          else ...[
            const SizedBox(height: 32),
            // The note is drawn in the margin of the page.
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                SizedBox(width: text == null ? 380 : 340, child: big),
                Positioned(bottom: -25, child: note),
              ],
            ),
            SizedBox(height: FullPage.footOf(context)),
          ],
        ],
      ),
    );
  }
}
