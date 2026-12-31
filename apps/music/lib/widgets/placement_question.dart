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
import '../components/pick_window.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/placement_test_screen.dart';
import '../state/path_placement.dart';
import '../state/today_ledger.dart';

/// Asks once, over the learning path, whether the player has played before
/// (change: add-music-placement-test).
class PlacementQuestionListener extends ConsumerStatefulWidget {
  const PlacementQuestionListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PlacementQuestionListener> createState() =>
      _PlacementQuestionListenerState();
}

class _PlacementQuestionListenerState
    extends ConsumerState<PlacementQuestionListener> {
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(placementOfferedProvider, (_, offered) {
      if (!offered) return;
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_ask()));
    }, fireImmediately: true);
  }

  /// Whether nothing covers the path: neither in its area nor over the rail.
  bool get _isInView {
    bool isOnTop(BuildContext context) =>
        ModalRoute.of(context)?.isCurrent ?? true;
    return isOnTop(context) && isOnTop(Navigator.of(context).context);
  }

  Future<void> _ask() async {
    if (_asked || !mounted || !_isInView) return;
    _asked = true;
    final plays = await showCymbraDialog<bool>(
      context,
      builder: (_) => const PlacementQuestion(),
    );
    if (!mounted) return;
    // Any answer is one, the cross too: it is not asked again.
    unawaited(ref.read(todayLedgerProvider.notifier).place(''));
    if (plays ?? false) openPlacementTest(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Drawings: `Refonte-test-question-*`.
class PlacementQuestion extends StatelessWidget {
  const PlacementQuestion({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PickWindow(
      title: l10n.placementQuestion,
      large: true,
      choices: [
        OpenRow(
          key: const Key('placement-beginner'),
          icon: Icons.menu_book,
          title: l10n.placementBeginner,
          text: l10n.placementBeginnerText,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        OpenRow(
          key: const Key('placement-player'),
          icon: Icons.piano,
          title: l10n.placementPlayer,
          text: l10n.placementPlayerText,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
