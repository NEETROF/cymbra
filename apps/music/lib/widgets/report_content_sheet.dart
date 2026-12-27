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

import '../components/form_window.dart';
import '../components/message_dialog.dart';
import '../components/short_message.dart';
import '../components/window_blocks.dart';
import '../components/window_rows.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/content_report_service.dart';
import '../state/content_report_notifier.dart';
import '../theme/redesign_theme.dart';

/// Opens the window that reports [targetId] to the moderators (change:
/// add-content-reporting).
///
/// Drawings: `Refonte-signaler-*`, `Refonte-signaler-echec-*`.
Future<void> showReportContentSheet(
  BuildContext context, {
  required ReportTarget target,
  required String targetId,
}) => showCymbraDialog<void>(
  context,
  builder: (_) => RedesignTheme(
    child: _ReportWindow(target: target, targetId: targetId),
  ),
);

class _ReportWindow extends ConsumerStatefulWidget {
  const _ReportWindow({required this.target, required this.targetId});

  final ReportTarget target;
  final String targetId;

  @override
  ConsumerState<_ReportWindow> createState() => _ReportWindowState();
}

class _ReportWindowState extends ConsumerState<_ReportWindow> {
  ReportReason _reason = ReportReason.copyright;
  final _note = TextEditingController();
  bool _failed = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _send() {
    setState(() => _failed = false);
    final note = _note.text;
    unawaited(
      ref
          .read(contentReportProvider.notifier)
          .submit(
            target: widget.target,
            targetId: widget.targetId,
            reason: _reason,
            note: note.length > kReportNoteMaxLength
                ? note.substring(0, kReportNoteMaxLength)
                : note,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sending = ref.watch(contentReportProvider.select((s) => s.sending));
    return _ReportOutcomeListener(
      onFailed: () => setState(() => _failed = true),
      child: FormWindow(
        title: switch (widget.target) {
          ReportTarget.catalogScore => l10n.reportPieceTitle,
          _ => l10n.reportSheetTitle,
        },
        text: l10n.reportSheetIntro,
        width: 620,
        phoneWidth: 700,
        side: [
          WindowField(
            key: const Key('report-note'),
            label: l10n.reportNoteLabel,
            controller: _note,
            large: true,
          ),
          if (_failed)
            WindowNote(
              icon: Icons.error_outline,
              title: l10n.reportFailedTitle,
              text: l10n.reportFailedText,
              error: true,
            ),
        ],
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('report-submit'),
            onPressed: sending ? null : _send,
            child: Text(_failed ? l10n.retry : l10n.reportSubmit),
          ),
        ],
        children: [
          WindowAnswers<ReportReason>(
            answers: {
              ReportReason.copyright: l10n.reportReasonCopyright,
              ReportReason.inappropriate: l10n.reportReasonInappropriate,
              ReportReason.wrongContent: l10n.reportReasonWrongContent,
              ReportReason.other: l10n.reportReasonOther,
            },
            selected: _reason,
            onSelected: (reason) => setState(() => _reason = reason),
          ),
        ],
      ),
    );
  }
}

/// Follows the report: closes the window and thanks once it is sent, says in the
/// window that it was not otherwise.
class _ReportOutcomeListener extends ConsumerWidget {
  const _ReportOutcomeListener({required this.onFailed, required this.child});

  final VoidCallback onFailed;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(contentReportProvider.select((s) => s.sentSeq), (prev, next) {
      if (prev == null || next <= prev) return;
      showShortMessage(context, AppLocalizations.of(context).reportSent);
      Navigator.of(context).pop();
    });
    ref.listen(contentReportProvider.select((s) => s.errorSeq), (prev, next) {
      if (prev == null || next <= prev) return;
      onFailed();
    });
    return child;
  }
}
