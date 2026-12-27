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
import '../components/score_file_row.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/batch_import_notifier.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/redesign_theme.dart';
import '../widgets/import_declaration.dart';
import '../widgets/see_my_scores_button.dart';

/// Adds several scores at once (change: add-private-score-catalog): one level and
/// one declaration for all of them, then a sequential run whose per-file outcomes
/// are listed. A file that fails never stops the others.
///
/// Pops with `true` when the whole import is over, and with nothing when the
/// player goes back to pick files again.
///
/// Drawings: `Refonte-import-plusieurs-*`, `Refonte-import-resultat-*`.
class BatchImportScreen extends ConsumerStatefulWidget {
  const BatchImportScreen({super.key});

  @override
  ConsumerState<BatchImportScreen> createState() => _BatchImportScreenState();
}

class _BatchImportScreenState extends ConsumerState<BatchImportScreen> {
  @override
  void initState() {
    super.initState();
    // Read the remaining allowance so the warning can be shown BEFORE any
    // upload runs. Failure is silent (see the notifier): not knowing must not
    // block an import the server may accept.
    Future.microtask(() {
      if (!mounted) return;
      ref.read(batchImportNotifierProvider.notifier)
        ..loadAllowance()
        ..loadTitles();
    });
  }

  @override
  Widget build(BuildContext context) => const RedesignTheme(
    child: _EmptiedSelectionListener(child: _BatchPage()),
  );
}

/// Leaves the page once every file has been taken out of the selection.
class _EmptiedSelectionListener extends ConsumerWidget {
  const _EmptiedSelectionListener({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(batchImportNotifierProvider.select((s) => s.files.isEmpty), (
      _,
      empty,
    ) {
      if (empty) Navigator.of(context).maybePop();
    });
    return child;
  }
}

class _BatchPage extends ConsumerWidget {
  const _BatchPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(batchImportNotifierProvider);
    final notifier = ref.read(batchImportNotifierProvider.notifier);
    final count = state.files.length;
    void close() => Navigator.of(context).maybePop(true);

    if (state.done) {
      return ClosablePage(
        title: l10n.importDone(state.importedCount),
        closeTooltip: l10n.importClose,
        onClose: close,
        actions: [SeeMyScoresButton(onLeave: close)],
        child: ScoreFileList(
          rows: [
            for (final result in state.results) _resultRow(context, result),
          ],
        ),
      );
    }

    return ClosablePage(
      title: l10n.importTitleMany(count),
      closeTooltip: l10n.importClose,
      onClose: close,
      child: ContentAndForm(
        content: ScoreFileList(
          rows: [
            for (final file in state.files)
              ScoreFileRow(
                title: state.titleOf(file),
                text: file.name,
                trailing: state.running
                    ? null
                    : IconButton(
                        onPressed: () => notifier.removeFile(file),
                        tooltip: l10n.importRemove(state.titleOf(file)),
                        color: context.tokens.mutedText,
                        icon: const Icon(Icons.close, size: 22),
                      ),
              ),
          ],
        ),
        form: ImportDeclaration(
          count: count,
          level: state.level,
          basis: state.rightsBasis,
          certified: state.rightsAck,
          enabled: !state.running,
          onLevel: notifier.setLevel,
          onBasis: notifier.setRightsBasis,
          onCertified: notifier.setRightsAck,
        ),
        action: FormAction(
          label: l10n.importAdd(count),
          icon: Icons.add,
          // Fire and react to state — never await the action here.
          onPressed: state.canStart ? notifier.run : null,
          warning: state.exceedsAllowance
              ? l10n.importLimitWarning(state.allowance!.remaining)
              : null,
          progress: state.running
              ? (
                  label: l10n.importProgress(state.currentIndex + 1, count),
                  value: count == 0 ? null : state.results.length / count,
                )
              : null,
        ),
      ),
    );
  }
}

/// One file and what became of it, in localized, non-technical wording.
Widget _resultRow(BuildContext context, BatchFileResult result) {
  final l10n = AppLocalizations.of(context);
  final tokens = context.tokens;
  final (label, icon, color, advice) = switch (result.outcome) {
    BatchOutcome.imported => (
      l10n.importAdded,
      Icons.check_circle,
      tokens.success,
      null,
    ),
    BatchOutcome.duplicate => (
      l10n.importAlready,
      Icons.content_copy,
      tokens.mutedText,
      null,
    ),
    BatchOutcome.invalid => (
      l10n.importUnreadable,
      Icons.error_outline,
      tokens.error,
      l10n.importCheckFile,
    ),
    BatchOutcome.quotaExceeded => (
      l10n.importLimitReached,
      Icons.error_outline,
      tokens.error,
      l10n.importTryLater,
    ),
    BatchOutcome.failed => (
      l10n.importNotAdded,
      Icons.error_outline,
      tokens.error,
      l10n.importTryLater,
    ),
  };
  return ScoreFileRow(
    title: result.title,
    text: advice ?? result.name,
    trailing: RowOutcome(label: label, icon: icon, color: color),
  );
}
