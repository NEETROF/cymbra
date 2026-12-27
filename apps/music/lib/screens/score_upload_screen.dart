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

import '../components/form_choices.dart';
import '../components/page_header.dart';
import '../components/paper_prompt.dart';
import '../components/score_file_row.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../services/file_picker_service.dart';
import '../services/score_upload_service.dart' show RightsBasis;
import '../state/batch_import_notifier.dart';
import '../state/contributed_scores.dart';
import '../state/drums_access.dart';
import '../state/score_upload_notifier.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/redesign_theme.dart';
import '../widgets/file_drop_area.dart';
import '../widgets/import_declaration.dart';
import '../widgets/score_check_sheet.dart';
import '../widgets/score_propose_sheet.dart';
import '../widgets/see_my_scores_button.dart';
import 'batch_import_screen.dart';

/// Adds a score in two steps: pick the file, then check it, declare it and add
/// it on one page. Reached from the catalogue, only when signed in. Picking
/// several files opens [BatchImportScreen] instead.
///
/// Drawings: `Refonte-import-*`, `Refonte-import-verifier-*`,
/// `Refonte-import-refus-*`; the result takes `Refonte-import-resultat-*`.
class ScoreUploadScreen extends StatelessWidget {
  const ScoreUploadScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const RedesignTheme(child: _BatchSelectionListener(child: _UploadPage()));
}

/// Owns the batch navigation side effect (change: add-private-score-catalog).
///
/// Picking several files publishes them in the import's state; this listener —
/// and nothing else — reacts by seeding the batch notifier and pushing its
/// screen, then clears the signal so coming back does not navigate again.
/// Keeping it in one dedicated widget near the top of the subtree is why no
/// build method has to carry navigation.
class _BatchSelectionListener extends ConsumerWidget {
  const _BatchSelectionListener({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<
      List<PickedScoreFile>
    >(scoreUploadNotifierProvider.select((s) => s.batchSelection), (
      previous,
      next,
    ) async {
      if (next.isEmpty) return;
      // The batch lives as long as its page: without a listener until that page
      // is built, the selection could be dropped before it opens.
      final batch = ref.listenManual(batchImportNotifierProvider, (_, _) {});
      ref.read(batchImportNotifierProvider.notifier).setFiles(next);
      ref.read(scoreUploadNotifierProvider.notifier).clearBatchSelection();
      final navigator = Navigator.of(context);
      final closed = await navigator.push(
        MaterialPageRoute<bool>(builder: (_) => const BatchImportScreen()),
      );
      batch.close();
      // Closing the batch closes the import; going back, or taking every file
      // out, returns here to pick again.
      if ((closed ?? false) && context.mounted) navigator.pop();
    });
    return child;
  }
}

class _UploadPage extends ConsumerWidget {
  const _UploadPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(scoreUploadNotifierProvider);
    if (state.isDone) return _ResultPage(state: state);
    // The system back undoes the last step, so that a wrong file can be changed;
    // the cross always leaves. While the score is sent, back leaves too: there is
    // no step to undo any more.
    final backToPick = state.isValidated && !state.submitting;
    return PopScope(
      canPop: !backToPick,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(scoreUploadNotifierProvider.notifier).reset();
      },
      child: ClosablePage(
        title: l10n.importTitle,
        closeTooltip: l10n.importClose,
        onClose: () => Navigator.of(context).pop(),
        child: state.isValidated ? _CheckStep(state: state) : _PickStep(state),
      ),
    );
  }
}

/// What a refused file says: the title, the end of the sentence that starts
/// with its name, and what to do about it.
({String title, String text, String? tip}) _refusal(
  AppLocalizations l10n,
  String code,
  String formatTip,
) => switch (code) {
  'no_notes' => (
    title: l10n.importNoNotesTitle,
    text: l10n.importNoNotesText,
    tip: l10n.importNoNotesTip,
  ),
  'too_large' => (
    title: l10n.importTooLargeTitle,
    text: l10n.importTooLargeText,
    tip: null,
  ),
  'unparseable' => (
    title: l10n.importNotScoreTitle,
    text: l10n.importNotScoreText,
    tip: formatTip,
  ),
  // The drum gate (change: add-drums-access): the file is fine, the feature is
  // not open to this caller.
  kDrumsNotAvailableCode => (
    title: l10n.importDrumsTitle,
    text: l10n.importDrumsText,
    tip: null,
  ),
  _ => (
    title: l10n.importUnreadable,
    text: l10n.importUnreadableText,
    tip: l10n.importCheckFile,
  ),
};

class _PickStep extends ConsumerWidget {
  const _PickStep(this.state);

  final ScoreUploadState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(scoreUploadNotifierProvider.notifier);
    final formatTip = context.metrics.compact
        ? l10n.importTipShort
        : l10n.importTip;
    final pick = state.validating ? null : notifier.pickForImport;
    final code = state.rejectCode;
    final Widget prompt;
    if (code != null) {
      final refusal = _refusal(l10n, code, formatTip);
      prompt = PaperPrompt(
        icon: Icons.error_outline,
        refused: true,
        title: refusal.title,
        subject: state.file?.name,
        text: refusal.text,
        actionLabel: l10n.importOtherFile,
        onAction: pick,
        tip: refusal.tip,
      );
    } else {
      final canDrop = isDesktopOrWebPlatform;
      prompt = PaperPrompt(
        icon: Icons.upload_file,
        title: canDrop ? l10n.importDropTitle : l10n.importPickTitle,
        text: l10n.importFormats,
        actionLabel: l10n.importPickButton,
        onAction: pick,
        tip: formatTip,
        dropArea: canDrop,
        busyLabel: state.validating ? l10n.importChecking : null,
      );
    }
    return FileDropArea(
      onDropped: state.validating ? null : notifier.importDropped,
      child: prompt,
    );
  }
}

class _CheckStep extends ConsumerWidget {
  const _CheckStep({required this.state});

  final ScoreUploadState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(scoreUploadNotifierProvider.notifier);
    return ContentAndForm(
      content: ScoreCheckSheet(summary: state.summary!),
      form: ImportDeclaration(
        count: 1,
        level: state.level,
        basis: state.rightsBasis,
        certified: state.rightsAck,
        enabled: !state.submitting,
        onLevel: notifier.setLevel,
        onBasis: notifier.setRightsBasis,
        onCertified: notifier.setRightsAck,
      ),
      action: FormAction(
        label: l10n.importAdd(1),
        icon: Icons.add,
        onPressed: state.canSubmit ? notifier.submit : null,
        error: switch (state.failure) {
          null => null,
          UploadFailure.duplicate => l10n.importFailedDuplicate,
          UploadFailure.limitReached => l10n.importFailedLimit,
          UploadFailure.invalid => l10n.importFailedInvalid,
          UploadFailure.sessionExpired => l10n.importFailedSession,
          UploadFailure.offline => l10n.importFailedOffline,
          UploadFailure.drumsNotAvailable => l10n.importFailedDrums,
          UploadFailure.other => l10n.importFailedOther,
        },
        progress: state.submitting
            ? (label: l10n.importProgressOne, value: null)
            : null,
      ),
    );
  }
}

class _ResultPage extends ConsumerWidget {
  const _ResultPage({required this.state});

  final ScoreUploadState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final added = state.result!;
    void close() => Navigator.of(context).pop();

    // Opt-in proposal (change: add-score-catalog-proposal): the score just added
    // is PRIVATE; the player may propose it to the public catalogue. Leaving the
    // page without it keeps the score private.
    Future<void> propose() async {
      final r = await showScoreProposeDialog(context);
      if (r == null) return;
      // Fire the action on the contributions notifier; the list reacts to state
      // and the library listener announces the outcome (the catalogue below stays
      // mounted), so nothing is claimed here before the server has answered.
      ref
          .read(myUploadsProvider.notifier)
          .proposeToPublicCatalog(
            added.id,
            license: r.license,
            attestation: true,
            attribution: r.attribution,
          );
      if (context.mounted) close();
    }

    return ClosablePage(
      title: l10n.importDone(1),
      closeTooltip: l10n.importClose,
      onClose: close,
      actions: [
        // A score declared for personal use can never be proposed.
        if (state.rightsBasis != RightsBasis.privateUse)
          ElevatedButton.icon(
            onPressed: propose,
            icon: const Icon(Icons.public),
            label: Text(l10n.scoreProposeAction),
          ),
        SeeMyScoresButton(onLeave: close),
      ],
      child: ScoreFileList(
        rows: [
          ScoreFileRow(
            title: added.title ?? state.fallbackTitle ?? state.file!.name,
            text: state.file!.name,
            trailing: RowOutcome(
              label: l10n.importAdded,
              icon: Icons.check_circle,
              color: context.tokens.success,
            ),
          ),
        ],
      ),
    );
  }
}
