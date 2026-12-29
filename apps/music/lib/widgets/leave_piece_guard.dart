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

import '../components/message_dialog.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/player_data.dart';
import '../state/player_notifier.dart';

/// Holds the way back while a piece is under way: it is paused first, then the
/// player says whether to leave it (change: restyle-music-app).
///
/// Drawings: `Refonte-lecteur-quitter-*`, `Refonte-batterie-quitter-*`,
/// `Refonte-lecteur-quitter-passage-*`.
class LeavePieceGuard extends ConsumerStatefulWidget {
  const LeavePieceGuard({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LeavePieceGuard> createState() => _LeavePieceGuardState();
}

class _LeavePieceGuardState extends ConsumerState<LeavePieceGuard> {
  bool _asking = false;

  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    final navigator = Navigator.of(context);
    final player = ref.read(playerProvider.notifier)..pauseForSettings();
    final leave = await showCymbraDialog<bool>(
      context,
      builder: (context) => _LeaveDialog(data: ref.read(playerProvider)),
    );
    _asking = false;
    if (!mounted) return;
    if (leave ?? false) {
      navigator.pop();
    } else {
      player.leaveSettings(resume: leave != null);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !ref.watch(playerProvider.select((d) => d.isUnderWay)),
    onPopInvokedWithResult: (popped, _) {
      if (!popped && ref.read(playerProvider).isUnderWay) unawaited(_ask());
    },
    child: widget.child,
  );
}

class _LeaveDialog extends StatelessWidget {
  const _LeaveDialog({required this.data});

  final PlayerData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (from, to) = (data.practiceStartMeasure, data.practiceEndMeasure);
    return MessageDialog(
      title: l10n.leavePieceTitle,
      text: data.isSelectiveRun && from != null && to != null
          ? l10n.leavePiecePassage(
              switch (to - from) {
                0 => 'one',
                1 => 'two',
                _ => 'other',
              },
              from + 1,
              to + 1,
            )
          : l10n.leavePieceBody,
      actions: [
        OutlinedButton(
          key: const Key('leave-piece'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.leavePieceConfirm),
        ),
        FilledButton(
          key: const Key('stay-in-piece'),
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.playSettingsResume),
        ),
      ],
    );
  }
}
