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
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../services/audio_service.dart';
import '../services/content_report_service.dart';
import '../services/curator_rewards_service.dart' show RewardShopItemView;
import '../services/private_soundfont_service.dart'
    show PrivateSoundFontException;
import '../services/soundfont_catalog_service.dart'
    show serverSoundFontsProvider;
import '../services/soundfont_importer.dart'
    show PickedSoundFont, SoundFontImportException, soundFontImporterProvider;
import '../services/soundfont_preview_service.dart'
    show SoundFontPreviewService, soundFontPreviewServiceProvider;
import '../services/soundfont_source.dart' show soundFontSourceProvider;
import '../state/imported_soundfonts.dart';
import '../state/piano_catalog.dart';
import '../state/player_data.dart' show scoreNoteEdges;
import '../state/reward_shop_notifier.dart';
import '../state/selected_piano.dart';
import '../state/session_notifier.dart';
import '../state/session_state.dart';
import '../state/sound_preview_sample.dart';
import '../theme/cymbra_theme.dart';
import 'plan_screen.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/report_content_sheet.dart';
import '../widgets/reward_celebration.dart';

/// The instrument-sound **hub** (change: add-soundfont-moderation), reached from
/// the home top bar. Modelled on the score hub: a search field over the sounds,
/// with "My instrument sounds" (the user's private, server-synced imports) first,
/// then the "Catalog" (built-in + downloadable). Tapping a sound auditions it by
/// playing a short bundled sample with that SoundFont loaded. Adding/renaming a
/// user sound opens a right end-drawer (the back-office-style flow).
class SoundFontsScreen extends ConsumerStatefulWidget {
  const SoundFontsScreen({super.key});

  @override
  ConsumerState<SoundFontsScreen> createState() => _SoundFontsScreenState();
}

class _SoundFontsScreenState extends ConsumerState<SoundFontsScreen>
    with SingleTickerProviderStateMixin {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// The font being renamed; `null` puts the add/edit drawer in add mode.
  PianoEntry? _editing;

  /// Bumped on every drawer open so the form resets its fields.
  int _openSeq = 0;

  /// Lowercased search query over sound labels.
  String _query = '';

  // --- Audition (sample playback) ------------------------------------------
  late final AudioService _audio;
  late final Ticker _ticker;

  /// Preview-clip auditioner for **locked** reward fonts — plays the server-rendered
  /// clip without ever downloading the font (change: add-soundfont-entitlement-previews).
  late final SoundFontPreviewService _preview;

  /// The selected piano's font path, captured on entry so we can restore the
  /// synth when leaving (auditioning swaps the active font globally).
  String? _restorePath;

  /// The id of the sound currently being auditioned, or `null`.
  String? _previewingId;

  /// Whether the current audition plays a server preview **clip** (locked font) vs.
  /// the local synth (free/owned/imported) — so [_stopPreview] tears down the right one.
  bool _previewViaClip = false;

  /// Ids of locked fonts discovered to have **no** server preview clip yet — their
  /// play control is greyed (degrade gracefully rather than erroring).
  final Set<String> _noPreview = <String>{};

  bool _seeded = false;
  Duration _lastTick = Duration.zero;
  double _elapsedMs = 0;
  final Set<int> _sounding = <int>{};

  @override
  void initState() {
    super.initState();
    _audio = ref.read(audioServiceProvider);
    unawaited(_audio.init());
    _preview = ref.read(soundFontPreviewServiceProvider);
    _ticker = createTicker(_onTick);
    // Pre-warm the (kept-alive) audition sample so the first tap plays without a
    // parse delay.
    ref.read(soundPreviewSampleProvider);
    unawaited(_captureRestore());
    // Refresh server-sourced state each time the hub is opened: the downloadable
    // catalog, and the private library (so a proposal accepted/rejected elsewhere
    // updates its status tag without a relaunch).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(serverSoundFontsProvider);
      ref.read(importedSoundFontsProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _audio.allNotesOff();
    // Stop any preview clip that may still be looping (captured reference — no
    // provider read during dispose).
    unawaited(_preview.stop());
    // Best-effort restore of the selected sound's font (captured reference — no
    // provider read during dispose).
    final path = _restorePath;
    if (path != null) unawaited(_audio.loadSoundFont(path));
    super.dispose();
  }

  Future<void> _captureRestore() async {
    try {
      final id = ref.read(selectedPianoProvider);
      final entry = ref
          .read(pianoCatalogProvider)
          .firstWhere((e) => e.id == id, orElse: () => defaultPiano);
      _restorePath = await ref.read(soundFontSourceProvider).resolve(entry);
    } catch (_) {
      // Non-fatal: without a restore path we just leave the last-loaded font.
    }
  }

  // --- Drawer (add / rename) -----------------------------------------------

  void _openAdd() {
    setState(() {
      _editing = null;
      _openSeq++;
    });
    _scaffoldKey.currentState?.openEndDrawer();
  }

  void _openEdit(PianoEntry entry) {
    setState(() {
      _editing = entry;
      _openSeq++;
    });
    _scaffoldKey.currentState?.openEndDrawer();
  }

  Future<void> _remove(PianoEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.soundfontsRemoveConfirm(entry.label)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.proposeCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.pianoRemove),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      if (_previewingId == entry.id) await _stopPreview();
      await ref.read(importedSoundFontsProvider.notifier).remove(entry.id);
    }
  }

  Future<void> _propose(PianoEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    // Re-proposing a rejected font requires a justification (change:
    // add-soundfont-uploader-attribution); the dialog gates submit on it and
    // shows the moderator's rejection reason.
    final rejected = entry.proposalStatus == 'rejected';
    final result =
        await showDialog<
          ({String license, String attribution, String? justification})
        >(
          context: context,
          builder: (_) => _ProposeDialog(
            rejected: rejected,
            rejectionReason: entry.proposalRejectionReason,
          ),
        );
    if (result == null) return;
    try {
      await ref
          .read(importedSoundFontsProvider.notifier)
          .proposeToPublicCatalog(
            entry.id,
            license: result.license,
            attribution: result.attribution,
            attestation: true,
            resubmissionNote: result.justification,
          );
      showAppSnackBar(messenger, l10n.proposeDone);
    } on PrivateSoundFontException catch (e) {
      // 409 = already in the catalog (already proposed, or identical content).
      showAppSnackBar(
        messenger,
        e.statusCode == 409 ? l10n.proposeAlreadyDone : l10n.proposeError,
      );
    } catch (_) {
      showAppSnackBar(messenger, l10n.proposeError);
    }
  }

  // --- Reward unlock -------------------------------------------------------

  /// Redeem the reward keyed by a locked catalog font's id (change: add-curation-
  /// rewards). Fire-and-observe: the shop notifier persists then refreshes, and a
  /// listener (wired in [build]) shows the celebration / error.
  void _redeemReward(String key) =>
      ref.read(rewardShopProvider.notifier).redeem(key);

  // --- Audition ------------------------------------------------------------

  /// Toggle auditioning [entry]. A **locked** reward font auditions via the
  /// server-rendered preview **clip** (its `.sf2` bytes are never downloaded); every
  /// other font (free / owned / imported) auditions via the local synth as before.
  Future<void> _togglePreview(PianoEntry entry, {bool locked = false}) async {
    if (_previewingId == entry.id) {
      await _stopPreview();
      return;
    }
    // Stop whatever is currently auditioning before starting a new one.
    await _stopPreview();
    if (locked) {
      await _auditionClip(entry);
    } else {
      await _auditionLocal(entry);
    }
  }

  /// Audition a resolvable font (free / owned / imported) with the local synth:
  /// resolve its `.sf2`, load it, and drive the bundled sample melody via the ticker.
  Future<void> _auditionLocal(PianoEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      final path = await ref.read(soundFontSourceProvider).resolve(entry);
      await _audio.loadSoundFont(path);
    } catch (_) {
      showAppSnackBar(messenger, l10n.soundfontsPreviewError);
      return;
    }
    if (!mounted) return;
    // Kick the sample load (parsed lazily; the ticker waits for it).
    ref.read(soundPreviewSampleProvider);
    _ticker.stop();
    _audio.allNotesOff();
    _sounding.clear();
    _seeded = false;
    _lastTick = Duration.zero;
    _elapsedMs = 0;
    setState(() {
      _previewViaClip = false;
      _previewingId = entry.id;
    });
    _ticker.start();
  }

  /// Audition a **locked** reward font via its server preview clip — the raw font is
  /// never downloaded. A missing clip (404) greys the control (no error); a real
  /// failure surfaces a snackbar.
  Future<void> _auditionClip(PianoEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final bool played;
    try {
      played = await _preview.audition(entry.id);
    } catch (_) {
      if (mounted) showAppSnackBar(messenger, l10n.soundfontsPreviewError);
      return;
    }
    if (!mounted) return;
    if (!played) {
      // No preview clip yet → grey this font's play control, hint, don't error.
      setState(() => _noPreview.add(entry.id));
      showAppSnackBar(messenger, l10n.soundfontsPreviewUnavailable);
      return;
    }
    setState(() {
      _previewViaClip = true;
      _previewingId = entry.id;
    });
  }

  Future<void> _stopPreview() async {
    if (_previewingId == null) return;
    if (_previewViaClip) {
      await _preview.stop();
    } else {
      _ticker.stop();
      _audio.allNotesOff();
      _sounding.clear();
      final path = _restorePath;
      if (path != null) {
        try {
          await _audio.loadSoundFont(path);
        } catch (_) {}
      }
    }
    if (mounted) {
      setState(() {
        _previewingId = null;
        _previewViaClip = false;
      });
    }
  }

  void _onTick(Duration elapsed) {
    final sample = ref.read(soundPreviewSampleProvider).valueOrNull;
    if (sample == null || sample.isEmpty) {
      _lastTick = elapsed;
      return;
    }
    if (!_seeded) {
      _elapsedMs = sample.startMs;
      _seeded = true;
      _lastTick = elapsed;
      return;
    }
    final dtMs = (elapsed - _lastTick).inMicroseconds / 1000.0;
    _lastTick = elapsed;
    if (dtMs <= 0 || dtMs > 100) return; // skip a stalled/huge frame

    var next = _elapsedMs + dtMs;
    if (sample.songEndMs > 0 && next >= sample.songEndMs) {
      // Loop the audition until the user stops it.
      _audio.allNotesOff();
      _sounding.clear();
      next = sample.startMs;
    } else {
      final edges = scoreNoteEdges(
        visible: sample.notes,
        from: _elapsedMs,
        to: next,
        sounding: _sounding,
      );
      for (final p in edges.stops) {
        _audio.noteOff(p);
        _sounding.remove(p);
      }
      for (final p in edges.starts) {
        _audio.noteOn(p);
        _sounding.add(p);
      }
    }
    _elapsedMs = next;
  }

  // --- Build ---------------------------------------------------------------

  bool _matchesQuery(PianoEntry p) =>
      _query.isEmpty || p.label.toLowerCase().contains(_query);

  /// Build a catalog sound card. A costed, not-yet-owned reward font (id == item
  /// key) shows its cost + a "Débloquer" affordance — but stays **auditionable**:
  /// you must be able to hear a sound before deciding to unlock it (only using it
  /// as the active instrument is gated, in `selectedPiano`).
  ///
  /// Locked is keyed on the COST alone, mirroring the server's entitlement gate
  /// (`soundfont_access::entitlement`, which deliberately ignores `redeemable`).
  /// `redeemable` only decides whether the shop offers it *yet*: a costed font
  /// awaiting release is locked and auditioned via its clip, but shown as coming
  /// soon rather than with a dead unlock button.
  Widget _buildCatalogCard(PianoEntry p, RewardShopItemView? item) {
    final locked = item != null && item.pointCost > 0 && !item.owned;
    final comingSoon = locked && !item.redeemable;
    // A locked font is auditioned via its preview clip. Grey the control **up front**
    // when the catalog reports no preview (`!p.hasPreview`); `_noPreview` is a runtime
    // fallback if a clip disappears between listing and tapping.
    final noPreview = locked && (!p.hasPreview || _noPreview.contains(p.id));
    return _SoundCard(
      entry: p,
      playing: _previewingId == p.id,
      // Auditionable whether or not it is locked — a preview is what sells it — but
      // disabled when a locked font has no preview clip yet.
      onTap: noPreview ? null : () => _togglePreview(p, locked: locked),
      locked: locked,
      lockCost: locked ? item.pointCost : null,
      // Only an actually-offered reward can be redeemed; a coming-soon one shows
      // its cost with no action.
      onRedeem: locked && item.redeemable ? () => _redeemReward(p.id) : null,
      comingSoon: comingSoon,
      previewUnavailable: noPreview,
      // Catalog fonts are contributed by other people (change:
      // add-content-reporting); the caller's own fonts are the other call site
      // and carry no report action.
      onReport: () => _report(p.id),
    );
  }

  /// Open the report sheet for a catalog font, or tell a signed-out visitor to
  /// sign in first — the RPC is bearer-authenticated, so the sheet would only end
  /// in a failure they cannot act on.
  void _report(String fontId) {
    final l10n = AppLocalizations.of(context);
    if (ref.read(sessionNotifierProvider) is! SessionAuthenticated) {
      showAppToast(
        Overlay.of(context, rootOverlay: true),
        l10n.reportSignInRequired,
      );
      return;
    }
    showReportContentSheet(
      context,
      target: ReportTarget.soundFont,
      targetId: fontId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(pianoCatalogProvider).where(_matchesQuery);
    final mine = catalog.where((p) => p.kind == PianoKind.user).toList();
    final unobtainable = ref.watch(unobtainableSoundIdsProvider);
    final cat = catalog
        .where((p) => p.kind != PianoKind.user && !unobtainable.contains(p.id))
        .toList(growable: false);
    // Cross-reference catalog fonts with reward-shop items (piano id == item key)
    // so a costed, unowned reward font shows a lock + cost + redeem affordance.
    final shopByKey = ref.watch(rewardShopItemsByKeyProvider);

    // Show a celebration (or error) exactly once per redeem, driven off the shop
    // notifier's transient cue — a side effect kept out of the card widgets.
    ref.listen(rewardShopProvider.select((s) => s.valueOrNull?.redeemSeq), (
      prev,
      next,
    ) {
      if (next == null || next == prev) return;
      final state = ref.read(rewardShopProvider).valueOrNull;
      if (state == null) return;
      if (state.redeemError) {
        showAppSnackBar(
          ScaffoldMessenger.of(context),
          l10n.rewardShopRedeemError,
        );
      } else if (state.lastRedeemedLabel != null) {
        showRewardCelebration(
          context,
          title: l10n.rewardCelebrationRedeemedTitle,
          message: l10n.rewardShopRedeemed(state.lastRedeemedLabel!),
          icon: Icons.music_note,
        );
      }
    });

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: CymbraColors.background,
      appBar: AppBar(
        title: Text(l10n.soundfontsTitle),
        backgroundColor: CymbraColors.surfaceContainerLowest,
        actions: [
          IconButton(
            icon: const Icon(Icons.library_add_outlined),
            tooltip: l10n.soundfontsAdd,
            onPressed: _openAdd,
          ),
          const SizedBox(width: 8),
        ],
      ),
      endDrawer: _SoundFontFormDrawer(
        key: ValueKey('${_editing?.id ?? "add"}-$_openSeq'),
        editing: _editing,
        onDone: () => _scaffoldKey.currentState?.closeEndDrawer(),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                style: const TextStyle(color: CymbraColors.onSurface),
                decoration: InputDecoration(
                  hintText: l10n.soundfontsSearchHint,
                  prefixIcon: const Icon(
                    Icons.search,
                    color: CymbraColors.outline,
                  ),
                  filled: true,
                  fillColor: CymbraColors.surfaceContainerHigh,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _SectionHeader(l10n.soundfontsSectionMine),
                  if (mine.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      child: Text(
                        l10n.soundfontsEmpty,
                        style: const TextStyle(
                          color: CymbraColors.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    for (final p in mine)
                      _SoundCard(
                        entry: p,
                        playing: _previewingId == p.id,
                        onTap: () => _togglePreview(p),
                        onRename: () => _openEdit(p),
                        onRemove: () => _remove(p),
                        // Propose only when synced AND not already proposed —
                        // except a REJECTED proposal, which may be re-proposed
                        // with a justification (change:
                        // add-soundfont-uploader-attribution). Once pending/
                        // accepted the card shows a status tag instead.
                        onPropose:
                            (p.remoteId != null &&
                                (p.proposalStatus == null ||
                                    p.proposalStatus == 'rejected'))
                            ? () => _propose(p)
                            : null,
                      ),
                  _SectionHeader(l10n.soundfontsSectionCatalog),
                  for (final p in cat) _buildCatalogCard(p, shopByKey[p.id]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    child: Text(
      text,
      style: const TextStyle(
        color: CymbraColors.onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// One sound row/card: a play/stop leading control (audition), the label + its
/// licence, and (for a user sound) rename / remove / propose actions. The whole
/// card is tappable to toggle the audition.
class _SoundCard extends StatelessWidget {
  const _SoundCard({
    required this.entry,
    required this.playing,
    required this.onTap,
    this.onRename,
    this.onRemove,
    this.onPropose,
    this.onReport,
    this.locked = false,
    this.lockCost,
    this.onRedeem,
    this.comingSoon = false,
    this.previewUnavailable = false,
  });

  final PianoEntry entry;
  final bool playing;

  /// The (locked) font has no server preview clip yet — the play control is greyed
  /// and non-interactive.
  final bool previewUnavailable;

  /// Tap toggles the audition; `null` disables it (a locked reward font).
  final VoidCallback? onTap;
  final VoidCallback? onRename;
  final VoidCallback? onRemove;
  final VoidCallback? onPropose;

  /// Report this font (change: add-content-reporting). Set only for catalog
  /// fonts, which are contributed by other people — you do not report yourself.
  final VoidCallback? onReport;

  /// This catalog font is a costed reward the caller has not yet unlocked.
  final bool locked;

  /// The reward's point cost (when [locked]).
  final int? lockCost;

  /// Redeem this reward (when [locked] and actually offered).
  final VoidCallback? onRedeem;

  /// The font is costed but not offered in the shop yet — locked, auditionable,
  /// and shown as coming soon instead of carrying an unlock action.
  final bool comingSoon;

  String? get _subtitle {
    final license = entry.license;
    if (license == null) return null;
    final attribution = entry.attribution;
    return attribution == null ? license : '$license · $attribution';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subtitle = _subtitle;
    // Opt-in public contributor credit of a user-contributed catalog font
    // (change: add-soundfont-uploader-attribution) — absent unless the uploader
    // has a public profile. Distinct from the licence attribution above.
    final credit = entry.contributorCredit;
    // The moderator's motive on a rejected proposal, shown to its uploader.
    final rejectionReason = entry.proposalStatus == 'rejected'
        ? entry.proposalRejectionReason
        : null;
    final subtitleLines = <Widget>[
      if (subtitle != null)
        Text(
          subtitle,
          style: const TextStyle(
            color: CymbraColors.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
      if (credit != null)
        Text(
          l10n.soundfontContributorCredit(credit),
          style: const TextStyle(
            color: CymbraColors.onSurfaceVariant,
            fontSize: 12,
            fontStyle: FontStyle.italic,
          ),
        ),
      if (rejectionReason != null)
        Text(
          l10n.proposeRejectedReason(rejectionReason),
          style: const TextStyle(
            color: CymbraColors.error,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
    ];
    return Card(
      color: CymbraColors.surfaceContainerHigh,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        onTap: onTap,
        // A play/stop control — a locked reward font is still auditionable (you
        // preview it, then decide to unlock); the lock is conveyed by the trailing
        // cost + "Débloquer" affordance. Greyed out only when a locked font has no
        // preview clip yet (nothing to hear).
        leading: Icon(
          previewUnavailable
              ? Icons.music_off_outlined
              : (playing ? Icons.stop_circle : Icons.play_circle_outline),
          color: previewUnavailable
              ? CymbraColors.outline
              : (playing
                    ? CymbraColors.primary
                    : CymbraColors.onSurfaceVariant),
          semanticLabel: previewUnavailable
              ? l10n.soundfontsPreviewUnavailable
              : (playing ? l10n.soundfontsStop : l10n.soundfontsPlay),
        ),
        // The label plus the font's instrument-family badge (change:
        // add-drum-audio-channel): the hub is not scoped to a score, so every
        // font of both families is listed and the family is made visible
        // instead of filtered on.
        title: Row(
          children: [
            Flexible(
              child: Text(
                entry.label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: CymbraColors.onSurface),
              ),
            ),
            const SizedBox(width: 8),
            _FamilyBadge(family: entry.family),
          ],
        ),
        subtitle: subtitleLines.isEmpty
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: subtitleLines,
              ),
        trailing: locked
            ? _RewardLock(
                cost: lockCost ?? 0,
                onRedeem: onRedeem,
                comingSoon: comingSoon,
              )
            : (onRename == null &&
                  onRemove == null &&
                  onPropose == null &&
                  onReport == null &&
                  entry.proposalStatus == null)
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (entry.proposalStatus != null)
                    _ProposalTag(status: entry.proposalStatus!),
                  if (onPropose != null)
                    IconButton(
                      tooltip: l10n.pianoPropose,
                      icon: const Icon(
                        Icons.publish_outlined,
                        color: CymbraColors.onSurfaceVariant,
                      ),
                      onPressed: onPropose,
                    ),
                  if (onRename != null)
                    IconButton(
                      tooltip: l10n.soundfontsRename,
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: CymbraColors.onSurfaceVariant,
                      ),
                      onPressed: onRename,
                    ),
                  if (onRemove != null)
                    IconButton(
                      tooltip: l10n.pianoRemove,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: CymbraColors.onSurfaceVariant,
                      ),
                      onPressed: onRemove,
                    ),
                  if (onReport != null)
                    IconButton(
                      key: const Key('soundfont-report'),
                      tooltip: l10n.reportAction,
                      icon: const Icon(
                        Icons.flag_outlined,
                        color: CymbraColors.onSurfaceVariant,
                      ),
                      onPressed: onReport,
                    ),
                ],
              ),
      ),
    );
  }
}

/// The trailing affordance for a locked reward font: its point cost + an Unlock
/// (redeem) button.
class _RewardLock extends StatelessWidget {
  const _RewardLock({
    required this.cost,
    required this.onRedeem,
    this.comingSoon = false,
  });

  final int cost;
  final VoidCallback? onRedeem;

  /// Costed but not offered yet — show the price with a "coming soon" tag rather
  /// than an unlock button that cannot do anything.
  final bool comingSoon;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.rewardShopCost(cost),
          style: const TextStyle(
            color: CymbraColors.primary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 8),
        if (comingSoon)
          // `redeemable = false` = "included in Premium" (change:
          // add-premium-subscription): not redeemable with points, unlocked by
          // the plan — the tag leads to the plan screen.
          TextButton.icon(
            key: const Key('soundfont-included-in-premium'),
            onPressed: () => openPlanScreen(context),
            icon: const Icon(Icons.workspace_premium, size: 16),
            label: Text(l10n.soundfontIncludedInPremium),
          )
        else
          FilledButton.icon(
            key: const Key('soundfont-unlock'),
            onPressed: onRedeem,
            icon: const Icon(Icons.workspace_premium, size: 16),
            label: Text(l10n.soundfontsUnlock),
          ),
      ],
    );
  }
}

/// A small pill showing a proposed sound's moderation status.
/// The instrument-family badge on every sound card (change:
/// add-drum-audio-channel), reusing the score vocabulary's family labels.
class _FamilyBadge extends StatelessWidget {
  const _FamilyBadge({required this.family});

  final SoundFamily family;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final percussion = family == SoundFamily.percussion;
    final label = percussion ? l10n.instrumentDrums : l10n.instrumentKeyboard;
    final color = percussion
        ? CymbraColors.tertiary
        : CymbraColors.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ProposalTag extends StatelessWidget {
  const _ProposalTag({required this.status});

  /// `pending` / `accepted` / `rejected`.
  final String status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (label, color) = switch (status) {
      'accepted' => (l10n.proposalStatusAccepted, CymbraColors.primary),
      'rejected' => (l10n.proposalStatusRejected, CymbraColors.error),
      _ => (l10n.proposalStatusPending, CymbraColors.onSurfaceVariant),
    };
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// The add/rename end-drawer. In add mode it picks a `.sf2` and names it; in edit
/// mode ([editing] set) it renames.
class _SoundFontFormDrawer extends ConsumerStatefulWidget {
  const _SoundFontFormDrawer({
    super.key,
    required this.editing,
    required this.onDone,
  });

  final PianoEntry? editing;
  final VoidCallback onDone;

  @override
  ConsumerState<_SoundFontFormDrawer> createState() =>
      _SoundFontFormDrawerState();
}

class _SoundFontFormDrawerState extends ConsumerState<_SoundFontFormDrawer> {
  late final TextEditingController _name = TextEditingController(
    text: widget.editing?.label ?? '',
  );
  PickedSoundFont? _picked;
  bool _busy = false;

  bool get _isEdit => widget.editing != null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await ref.read(soundFontImporterProvider).pick();
      if (picked == null) return; // cancelled
      setState(() {
        _picked = picked;
        if (_name.text.trim().isEmpty) _name.text = picked.suggestedLabel;
      });
    } on SoundFontImportException {
      showAppSnackBar(messenger, l10n.pianoImportInvalid);
    } catch (_) {
      // Transient picker error — nothing to surface.
    }
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    setState(() => _busy = true);
    final notifier = ref.read(importedSoundFontsProvider.notifier);
    try {
      if (_isEdit) {
        await notifier.rename(widget.editing!.id, name);
      } else {
        await notifier.addImport(_picked!.bytes, name);
      }
      widget.onDone();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canSubmit =
        !_busy && _name.text.trim().isNotEmpty && (_isEdit || _picked != null);
    return Drawer(
      backgroundColor: CymbraColors.surfaceContainerHigh,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEdit ? l10n.soundfontsEditTitle : l10n.soundfontsAddTitle,
                style: const TextStyle(
                  color: CymbraColors.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              if (!_isEdit) ...[
                OutlinedButton.icon(
                  onPressed: _busy ? null : _choose,
                  icon: const Icon(Icons.folder_open),
                  label: Text(
                    _picked == null
                        ? l10n.soundfontsChooseFile
                        : _picked!.suggestedLabel,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _name,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: CymbraColors.onSurface),
                decoration: InputDecoration(labelText: l10n.soundfontsName),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _busy ? null : widget.onDone,
                    child: Text(l10n.proposeCancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: canSubmit ? _submit : null,
                    child: Text(
                      _isEdit ? l10n.soundfontsRename : l10n.soundfontsAdd,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The predefined libre licences a user may declare when proposing a sound (only
/// CC0 / CC-BY family — the catalog rejects anything else).
const List<String> _proposeLicenses = [
  'CC0-1.0',
  'CC-BY 3.0',
  'CC-BY 4.0',
  'CC-BY-SA 4.0',
];

/// Propose dialog: a licence **combobox** (predefined choices) with a short
/// description of the selection, plus attribution + a right-to-distribute
/// attestation. Returns `(license, attribution, justification)` on submit.
///
/// When re-proposing a **rejected** font ([rejected], change:
/// add-soundfont-uploader-attribution) it shows the moderator's
/// [rejectionReason] and requires a non-empty justification before submit —
/// mirroring the score propose sheet.
class _ProposeDialog extends StatefulWidget {
  const _ProposeDialog({this.rejected = false, this.rejectionReason});

  final bool rejected;
  final String? rejectionReason;

  @override
  State<_ProposeDialog> createState() => _ProposeDialogState();
}

class _ProposeDialogState extends State<_ProposeDialog> {
  String _license = _proposeLicenses.first;
  final _attribution = TextEditingController();
  final _justification = TextEditingController();
  bool _attested = false;

  @override
  void dispose() {
    _attribution.dispose();
    _justification.dispose();
    super.dispose();
  }

  String _licenseDescription(AppLocalizations l10n) {
    if (_license.startsWith('CC0')) return l10n.licenseDescCc0;
    if (_license.startsWith('CC-BY-SA')) return l10n.licenseDescCcbysa;
    return l10n.licenseDescCcby;
  }

  bool get _canSubmit =>
      _attested && (!widget.rejected || _justification.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reason = widget.rejectionReason;
    return AlertDialog(
      title: Text(l10n.proposeTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.rejected && reason != null) ...[
              Text(
                l10n.proposeRejectedReason(reason),
                style: const TextStyle(
                  color: CymbraColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(l10n.proposeIntro),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _license,
              decoration: InputDecoration(labelText: l10n.proposeLicense),
              items: [
                for (final l in _proposeLicenses)
                  DropdownMenuItem<String>(value: l, child: Text(l)),
              ],
              onChanged: (v) => setState(() => _license = v ?? _license),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _licenseDescription(l10n),
                style: const TextStyle(
                  color: CymbraColors.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _attribution,
              decoration: InputDecoration(labelText: l10n.proposeAttribution),
            ),
            if (widget.rejected) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _justification,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: l10n.proposeJustification,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _attested,
              onChanged: (v) => setState(() => _attested = v ?? false),
              title: Text(l10n.proposeAttest),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.proposeCancel),
        ),
        FilledButton(
          onPressed: _canSubmit
              ? () => Navigator.of(context).pop((
                  license: _license,
                  attribution: _attribution.text.trim(),
                  justification: widget.rejected
                      ? _justification.text.trim()
                      : null,
                ))
              : null,
          child: Text(l10n.proposeSubmit),
        ),
      ],
    );
  }
}
