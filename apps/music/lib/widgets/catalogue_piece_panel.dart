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

import '../components/buttons.dart';
import '../components/message_dialog.dart';
import '../components/short_message.dart';
import '../components/opening_staff.dart';
import '../components/piece_panel.dart';
import '../components/score_bar.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../services/content_report_service.dart';
import '../services/score_upload_service.dart' show ScoreCollection;
import '../state/catalog_search_notifier.dart';
import '../state/collection_changes.dart';
import '../state/contributed_scores.dart';
import '../state/now_provider.dart';
import '../state/points_movement.dart' show dayKind, shortDay;
import '../state/practice_places.dart';
import '../state/recent_pieces.dart';
import '../state/score_catalog.dart';
import '../state/score_collections.dart';
import '../state/score_preview_playback.dart';
import '../state/session_notifier.dart';
import '../state/session_state.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/redesign_theme.dart';
import 'collection_bar.dart';
import 'leaderboard_view.dart';
import 'piece_facts.dart';
import 'report_content_sheet.dart';
import 'score_card.dart';
import 'score_propose_sheet.dart';
import 'tries_curve.dart';
import 'way_scores_of.dart';

/// The piece chosen in the catalogue, and everything one can do with it.
///
/// Drawings: `Refonte-catalogue-*`, `Refonte-batterie-catalogue-*`,
/// `Refonte-catalogue-mes-*`, `Refonte-collection-*`, `Refonte-favoris-*`.
class CataloguePiecePanel extends ConsumerWidget {
  const CataloguePiecePanel({
    super.key,
    required this.entry,
    required this.onPlay,
  });

  final CatalogEntry entry;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final own = this.entry.isContributed;
    final entry = own ? this.entry : _filed(ref);
    final favorite = ref.watch(
      catalogSearchProvider.select((s) => s.isFavorite(entry)),
    );
    final collections =
        ref.watch(scoreCollectionsProvider).valueOrNull ?? const [];
    final shown = ref.watch(
      catalogSearchProvider.select((s) => s.collectionId),
    );
    final collection = collections
        .where(
          (c) => c.id == shown && (own || entry.collectionIds.contains(shown)),
        )
        .firstOrNull;
    return PiecePanel(
      openingNotes: entry.openingNotes,
      drums: entry.instrument == ScoreInstrument.percussion,
      timeSignature: entry.timeSig,
      title: entry.displayTitle(l10n),
      subtitle: scoreSubtitle(entry, l10n),
      facts: pieceFacts(context, entry, collections: collections),
      score: switch (ref.watch(
        playedByIdProvider.select((played) => played[entry.id]),
      )) {
        final piece? when listedScore(piece) != null =>
          hasWays(piece)
              ? _ways(context, ref, piece)
              : _score(context, ref, piece),
        _ => null,
      },
      notes: own && compact ? _notes(l10n, collections, collection) : const [],
      apart: collection == null ? null : _takeOut(l10n, ref, collection),
      corner: own || entry.catalogId != null
          ? _Heart(
              on: favorite,
              onPressed: () => own
                  ? _toggleOwn(ref)
                  : ref.read(catalogSearchProvider.notifier).toggleSave(entry),
            )
          : null,
      sideBySide: !own,
      secondary: own ? _propose(context, ref) : _extract(context, ref),
      main: FilledButton.icon(
        key: const Key('hub-play'),
        onPressed: onPlay,
        icon: const Icon(Icons.play_arrow),
        label: Text(l10n.cataloguePlay),
      ),
      links: own ? _ownLinks(context, ref) : _links(context, ref),
    );
  }

  Widget _score(BuildContext context, WidgetRef ref, PlayedPiece piece) {
    final l10n = AppLocalizations.of(context);
    final steps = ref.watch(practiceStepsProvider);
    final now = ref.watch(nowFnProvider)();
    final score = shownScore(piece.best!);
    return PanelScore(
      key: const Key('hub-score'),
      score: l10n.homeScore(score),
      title: l10n.scoresBest,
      text: piece.tryCount == 0
          ? null
          : l10n.scoresTriesLast(
              piece.tryCount,
              dayKind(piece.playedAt, now),
              shortDay(l10n, piece.playedAt, now),
            ),
      bar: ScoreBar(
        value: score / 100,
        steps: [steps.free / 100, steps.mastered / 100],
        // High enough is not always mastered: it may have been slower.
        masteredAt: piece.mastered ? 0 : double.infinity,
        semanticLabel: l10n.homeScoreSpoken(score),
      ),
      curve: piece.tries.isEmpty || context.isUpright
          ? null
          : TriesCurve(piece: piece, named: false),
    );
  }

  Widget _ways(BuildContext context, WidgetRef ref, PlayedPiece piece) {
    final l10n = AppLocalizations.of(context);
    final steps = ref.watch(practiceStepsProvider);
    return PanelWays(
      key: const Key('hub-score'),
      brief: context.metrics.compact || context.isUpright,
      title: l10n.scoresBests,
      tries: piece.tryCount == 0 ? null : l10n.scoresPlayed(piece.tryCount),
      ways: wayScores(context, piece),
      steps: [steps.free, steps.mastered],
      text: isFreed(piece.best, steps)
          ? null
          : l10n.scoresWholeFrees(wholeName(piece), steps.free),
      curve: piece.tries.isEmpty
          ? null
          : TriesCurve(piece: piece, named: false),
    );
  }

  /// The piece of the catalogue, with the collections the player put it in.
  CatalogEntry _filed(WidgetRef ref) {
    final filed = ref.watch(filedCataloguePiecesProvider).valueOrNull;
    final ids = filed?.where((e) => e.id == entry.id).firstOrNull;
    return entry.filedIn(ids?.collectionIds ?? const []);
  }

  /// The button that takes the score out of [shown] already names it, and the
  /// one that proposes the score already says that it was not.
  List<String> _notes(
    AppLocalizations l10n,
    List<ScoreCollection> collections,
    ScoreCollection? shown,
  ) => switch (shown) {
    null => ownNotes(l10n, entry, collections),
    _ when entry.proposalStatus == null && !entry.isPrivateUse => const [],
    _ => [ownState(l10n, entry).sentence],
  };

  /// Takes the score out of the collection on screen. Nothing is deleted and
  /// the message takes it back, so nothing is asked first.
  Widget _takeOut(
    AppLocalizations l10n,
    WidgetRef ref,
    ScoreCollection collection,
  ) => QuietLink(
    key: const Key('hub-take-out'),
    icon: Icons.remove_circle_outline,
    label: l10n.collectionsTakeOut(collection.name),
    stands: true,
    onPressed: ref.watch(collectionChangesProvider.select((s) => s.busy))
        ? null
        : () => unawaited(
            ref
                .read(collectionChangesProvider.notifier)
                .file(entry, removed: [collection]),
          ),
  );

  Widget? _extract(BuildContext context, WidgetRef ref) {
    final id = entry.catalogId;
    if (id == null || !entry.hasPreview) return null;
    final l10n = AppLocalizations.of(context);
    final playback = ref.watch(scorePreviewPlaybackProvider);
    final active = playback.playingId == id || playback.loadingId == id;
    return ElevatedButton.icon(
      key: const Key('hub-extract'),
      onPressed: playback.missing.contains(id)
          ? null
          : () => ref.read(scorePreviewPlaybackProvider.notifier).toggle(id),
      icon: Icon(active ? Icons.stop : Icons.volume_up),
      label: Text(
        active
            ? l10n.catalogPreviewStop
            : context.metrics.compact || context.isUpright
            ? l10n.catalogPreviewPlay
            : l10n.catalogUnlockListen,
      ),
    );
  }

  /// Offered while the score is neither proposed nor for personal use only.
  Widget? _propose(BuildContext context, WidgetRef ref) {
    final status = entry.proposalStatus;
    if (entry.isPrivateUse || (status != null && status != 'rejected')) {
      return null;
    }
    final l10n = AppLocalizations.of(context);
    return ElevatedButton.icon(
      key: const Key('hub-propose'),
      onPressed: () => unawaited(_openProposal(context, ref)),
      icon: const Icon(Icons.upload),
      label: Text(
        status == null ? l10n.scoreProposeAction : l10n.scoreProposeAgain,
      ),
    );
  }

  List<Widget> _links(BuildContext context, WidgetRef ref) {
    final id = entry.catalogId;
    if (id == null) return const [];
    final l10n = AppLocalizations.of(context);
    final filed = _filed(ref);
    return [
      _file(context, filed),
      QuietLink(
        key: const Key('hub-ranking'),
        icon: Icons.emoji_events_outlined,
        label: l10n.leaderboardTitle,
        onPressed: () => showLeaderboard(
          context,
          scoreId: id,
          title: entry.displayTitle(l10n),
          opening: OpeningStaff(
            openingNotes: entry.openingNotes,
            drums: entry.instrument == ScoreInstrument.percussion,
            timeSignature: entry.timeSig,
          ),
        ),
      ),
      QuietLink(
        key: const Key('hub-report'),
        icon: Icons.outlined_flag,
        label: l10n.reportAction,
        onPressed: () => _report(context, ref, id),
      ),
    ];
  }

  Widget _file(BuildContext context, CatalogEntry entry) => QuietLink(
    key: const Key('hub-file'),
    icon: Icons.folder_outlined,
    label: AppLocalizations.of(context).catalogueFile,
    onPressed: () => showAddToCollection(context, entry),
  );

  List<Widget> _ownLinks(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return [
      _file(context, entry),
      QuietLink(
        key: const Key('hub-delete'),
        icon: Icons.delete_outline,
        label: l10n.catalogueDelete,
        onPressed: () => unawaited(_confirmDelete(context, ref)),
      ),
    ];
  }

  void _toggleOwn(WidgetRef ref) => unawaited(
    ref
        .read(myUploadsProvider.notifier)
        .toggleFavorite(entry.contributedId!, favorite: !entry.favorite),
  );

  /// Reports a piece. The server needs an account, so a visitor is told so
  /// instead of filling a form for nothing.
  void _report(BuildContext context, WidgetRef ref, String id) {
    if (ref.read(sessionNotifierProvider) is! SessionAuthenticated) {
      showShortMessage(
        context,
        AppLocalizations.of(context).reportSignInRequired,
      );
      return;
    }
    unawaited(
      showReportContentSheet(
        context,
        target: ReportTarget.catalogScore,
        targetId: id,
      ),
    );
  }

  /// Deletes one of the player's scores for good, once confirmed.
  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final uploads = ref.read(myUploadsProvider.notifier);
    final confirmed = await showCymbraDialog<bool>(
      context,
      builder: (dialog) => RedesignTheme(
        child: MessageDialog(
          title: l10n.catalogueDeleteTitle(entry.displayTitle(l10n)),
          text: l10n.catalogueDeleteText,
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: Text(l10n.catalogueKeep),
            ),
            DangerButton(
              label: l10n.catalogueDelete,
              onPressed: () => Navigator.of(dialog).pop(true),
            ),
          ],
        ),
      ),
    );
    if (confirmed ?? false) unawaited(uploads.delete(entry.contributedId!));
  }

  Future<void> _openProposal(BuildContext context, WidgetRef ref) async {
    final uploads = ref.read(myUploadsProvider.notifier);
    final answer = await showScoreProposeDialog(
      context,
      rejected: entry.proposalStatus == 'rejected',
      rejectionReason: entry.proposalRejectionReason,
    );
    if (answer == null) return;
    // The library's listener says how it went.
    unawaited(
      uploads.proposeToPublicCatalog(
        entry.contributedId!,
        license: answer.license,
        attestation: true,
        attribution: answer.attribution,
        resubmissionNote: answer.justification,
      ),
    );
  }
}

class _Heart extends StatelessWidget {
  const _Heart({required this.on, required this.onPressed});

  final bool on;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      key: const Key('hub-heart'),
      isSelected: on,
      icon: const Icon(Icons.favorite_border),
      selectedIcon: const Icon(Icons.favorite),
      tooltip: on ? l10n.scoreHubRemoveFromLibrary : l10n.scoreHubAddToLibrary,
      onPressed: onPressed,
    );
  }
}
