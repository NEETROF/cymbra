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

import '../components/sheet_loading.dart';
import '../components/state_panels.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/notation_data.dart';
import '../state/notation_notifier.dart';
import '../state/score_catalog.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import 'player_screen.dart';

/// How long the sheet "on its way" stays at least, so that a fast load does not
/// flash.
const Duration kSheetLoadingMinimum = Duration(milliseconds: 550);

/// A piece being opened: its sheet on the way, then the player.
///
/// It keeps the notation alive, so the score loads once. A piece that needs the
/// network says so here and can be tried again; any other failure closes the
/// screen and is handed to whoever opened it.
class PieceScreen extends ConsumerStatefulWidget {
  const PieceScreen({super.key, required this.entry});

  final CatalogEntry entry;

  @override
  ConsumerState<PieceScreen> createState() => _PieceScreenState();
}

class _PieceScreenState extends ConsumerState<PieceScreen> {
  Timer? _minimum;
  bool _waited = false;
  bool _playing = false;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void dispose() {
    _minimum?.cancel();
    super.dispose();
  }

  void _wait() {
    _waited = false;
    _minimum = Timer(kSheetLoadingMinimum, () {
      _waited = true;
      _settle(ref.read(notationProvider));
    });
  }

  void _settle(NotationData notation) {
    if (!_waited || _playing || _left) return;
    if (notation.hasDocument) {
      setState(() => _playing = true);
    } else if (notation.failure case final failure?) {
      if (failure == ScoreLoadFailure.offlineUnavailable) {
        setState(() {});
      } else {
        _left = true;
        Navigator.of(context).pop(failure);
      }
    }
  }

  void _retry() {
    ref.read(notationProvider.notifier).retry();
    _wait();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(notationProvider, (_, next) => _settle(next));
    if (_playing) return const PlayerScreen();
    final l10n = AppLocalizations.of(context);
    final absent =
        _waited &&
        ref.watch(notationProvider).failure ==
            ScoreLoadFailure.offlineUnavailable;
    return PopScope(
      // Leaving gives the load up: its late result is then ignored.
      onPopInvokedWithResult: (_, _) {
        if (_playing || _left) return;
        _left = true;
        ref.read(selectedScoreProvider.notifier).clear();
      },
      child: RedesignTheme(
        child: Builder(
          builder: (context) => _Frame(
            entry: widget.entry,
            child: absent
                ? EmptyState(
                    title: l10n.playerAbsentTitle,
                    text: context.metrics.compact
                        ? l10n.playerAbsentBodyShort
                        : l10n.playerAbsentBody,
                    actions: [
                      FilledButton.icon(
                        key: const Key('piece-retry'),
                        onPressed: _retry,
                        icon: const Icon(Icons.refresh),
                        label: Text(l10n.retry),
                      ),
                      ElevatedButton(
                        key: const Key('piece-back'),
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: Text(
                          context.metrics.compact
                              ? l10n.playerAbsentBackShort
                              : l10n.playerAbsentBack,
                        ),
                      ),
                    ],
                  )
                : SheetLoading(title: l10n.playerSheetArriving),
          ),
        ),
      ),
    );
  }
}

/// The way back, the name of the piece, and one sheet under them.
class _Frame extends StatelessWidget {
  const _Frame({required this.entry, required this.child});

  final CatalogEntry entry;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final side = compact ? 16.0 : 32.0;
    return Scaffold(
      body: SafeArea(
        bottom: !compact,
        child: Column(
          children: [
            SizedBox(
              height: compact ? 56 : 80,
              child: Padding(
                padding: EdgeInsets.only(left: side - 12, right: side),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      tooltip: l10n.backToLibrary,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    SizedBox(width: compact ? 4 : 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              entry.displayTitle(l10n),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.title(
                                compact ? TitleSize.s16 : TitleSize.s20,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            entry.displayComposer(l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.muted(
                              compact ? TextSize.s12 : TextSize.s14,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, 0, side, compact ? 18 : 36),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
