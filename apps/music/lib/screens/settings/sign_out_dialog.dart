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

import '../../components/message_dialog.dart';
import '../../components/notice_dialog.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/sign_out.dart';

/// Shown while [SignOut] asks something. It closes by itself when it no longer does.
Future<void> showSignOutDialog(BuildContext context) =>
    showCymbraDialog<void>(context, builder: (_) => const SignOutDialog());

/// Drawings: `Refonte-deconnexion-{envoi,reste,hors}-*`.
class SignOutDialog extends ConsumerStatefulWidget {
  const SignOutDialog({super.key});

  @override
  ConsumerState<SignOutDialog> createState() => _SignOutDialogState();
}

class _SignOutDialogState extends ConsumerState<SignOutDialog> {
  /// What it says stays while it goes away.
  late SignOutState _shown = ref.read(signOutProvider);

  void _close() => Navigator.pop(context);

  @override
  Widget build(BuildContext context) {
    ref.listen(signOutProvider, (_, next) {
      if (next.asks) {
        setState(() => _shown = next);
      } else if (ModalRoute.of(context)?.isCurrent ?? false) {
        _close();
      }
    });
    final l10n = AppLocalizations.of(context);
    final (:step, :count) = _shown;
    final cancel = Text(l10n.cancel);
    if (step == SignOutStep.sending) {
      return NoticeDialog(
        icon: Icons.sync,
        title: l10n.signOutSendingTitle,
        text: l10n.signOutSendingBody(count),
        other: OutlinedButton(
          key: const Key('signout-stay'),
          onPressed: _close,
          child: cancel,
        ),
      );
    }
    final signOut = ref.read(signOutProvider.notifier);
    final offline = step == SignOutStep.offline;
    return NoticeDialog(
      title: l10n.signOutUnsentTitle(count),
      text: offline
          ? l10n.signOutOfflineBody(count)
          : l10n.signOutFailedBody(count),
      onClose: _close,
      closeLabel: l10n.soundsClose,
      other: OutlinedButton(
        key: const Key('signout-anyway'),
        onPressed: signOut.leave,
        child: Text(l10n.signOutAnyway),
      ),
      main: offline
          ? FilledButton(
              key: const Key('signout-stay'),
              onPressed: _close,
              child: cancel,
            )
          : FilledButton(
              key: const Key('signout-retry'),
              onPressed: signOut.ask,
              child: Text(l10n.syncRetry),
            ),
    );
  }
}
