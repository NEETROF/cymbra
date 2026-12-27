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
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/piece_card.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/my_standings_notifier.dart';
import '../state/score_catalog.dart';
import '../state/score_preview_playback.dart';
import '../theme/cymbra_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'catalog_access_widgets.dart';
import 'difficulty_badge.dart';
import 'leaderboard_view.dart';

/// A friendly name for a crawler source code, or `null` to omit (dev/unknown).
String? _sourceLabel(String? source) => switch (source) {
  'pdmx' => 'PDMX',
  'openscore' => 'OpenScore',
  'musetrainer' => 'MuseTrainer',
  'mutopia' => 'Mutopia',
  'eduardomourar' => 'GitHub · eduardomourar',
  // A user-proposed score has no dataset origin — it is credited to its proposer
  // instead, and only when they opted into a public profile (change:
  // add-score-catalog-proposal). Never surface the raw sentinel.
  null || '' || 'seed' || 'user-proposal' => null,
  final s => s,
};

/// The attribution line for a score card. For an upload: "{handle} · Cymbra".
/// For a catalog score: its origin — the proposer's opt-in public credit
/// ("proposé par @pseudo") for a user-proposed score, else the crawler source —
/// plus the arranger when known. `null` for bundled scores (nothing to show).
String? _attributionLine(CatalogEntry entry, AppLocalizations l10n) {
  if (entry.uploaderHandle case final handle? when handle.isNotEmpty) {
    return '$handle · Cymbra';
  }
  final parts = <String>[];
  if (entry.contributorCredit case final credit? when credit.isNotEmpty) {
    parts.add(l10n.scoreContributorCredit(credit));
  } else if (_sourceLabel(entry.source) case final origin?) {
    parts.add('via $origin');
  }
  final arranger = entry.arranger;
  if (arranger != null && arranger.isNotEmpty) parts.add('arr. $arranger');
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Where a catalogue score comes from, and who arranged it; `null` when unknown.
String? scoreSource(CatalogEntry entry, AppLocalizations l10n) {
  final parts = [
    if (entry.contributorCredit case final credit? when credit.isNotEmpty)
      l10n.scoreContributorCredit(credit)
    else
      ?_sourceLabel(entry.source),
    if (entry.arranger case final arranger? when arranger.isNotEmpty)
      'arr. $arranger',
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// The line under the title: the composer, else that the player added it.
String scoreSubtitle(CatalogEntry entry, AppLocalizations l10n) {
  final composer = entry.displayComposer(l10n);
  return composer.isEmpty && entry.isContributed
      ? l10n.catalogueAddedByYou
      : composer;
}

/// How fast a piece is, in one word: the bands of the tempo filter. `null` when
/// its tempo is unknown.
String? tempoWord(AppLocalizations l10n, int? bpm) => switch (bpm) {
  null => null,
  <= 75 => l10n.scoreHubTempoSlow,
  <= 120 => l10n.scoreHubTempoModerate,
  _ => l10n.scoreHubTempoFast,
};

/// [entry] as a card of the redesign: its opening notes, its words in the app's
/// language, and the button that plays its extract when it has one.
///
/// Drawings: `Refonte-catalogue-*`, `Refonte-batterie-catalogue-*`.
class EntryCard extends StatelessWidget {
  const EntryCard({
    super.key,
    required this.entry,
    required this.onPressed,
    this.selected = false,
    this.showTempo = true,
    this.trailing,
  });

  final CatalogEntry entry;
  final VoidCallback onPressed;
  final bool selected;

  /// Left out when [trailing] needs the room.
  final bool showTempo;

  /// At the end of the level line, such as a score.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final catalogId = entry.catalogId;
    return PieceCard(
      openingNotes: entry.openingNotes,
      drums: entry.instrument == ScoreInstrument.percussion,
      timeSignature: entry.timeSig,
      title: entry.displayTitle(l10n),
      subtitle: scoreSubtitle(entry, l10n),
      level: entry.level.index + 1,
      levelLabel: [
        entry.level.localizedLabel(l10n),
        // A row has no room for the tempo.
        if (showTempo && !context.metrics.compact)
          ?tempoWord(l10n, entry.tempoBpm),
      ].join(' · '),
      selected: selected,
      onPressed: onPressed,
      trailing: trailing,
      corner: entry.hasPreview && catalogId != null
          ? _PreviewDisc(
              catalogId: catalogId,
              title: entry.displayTitle(l10n),
              behind: selected ? context.tokens.raised : null,
            )
          : null,
    );
  }
}

/// Plays the extract of a piece from its card, or stops it.
class _PreviewDisc extends ConsumerWidget {
  const _PreviewDisc({
    required this.catalogId,
    required this.title,
    required this.behind,
  });

  final String catalogId;
  final String title;
  final Color? behind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final playback = ref.watch(scorePreviewPlaybackProvider);
    // Asked for, whether its sound has arrived or not: the same tap stops it.
    final active =
        playback.playingId == catalogId || playback.loadingId == catalogId;
    return DiscButton(
      key: Key('score-preview-$catalogId'),
      icon: active ? Icons.stop : Icons.play_arrow,
      label: active ? l10n.catalogPreviewStop : l10n.listenToExtractOf(title),
      behind: behind,
      onPressed: playback.missing.contains(catalogId)
          ? null
          : () => ref
                .read(scorePreviewPlaybackProvider.notifier)
                .toggle(catalogId),
    );
  }
}

/// A score tile used across the Score Hub and the library: a generated cover, a
/// difficulty badge, the title/composer, and an optional top-right [action]
/// (save / remove / delete — the caller decides, since each surface differs).
class ScoreCard extends StatelessWidget {
  const ScoreCard({
    super.key,
    required this.entry,
    required this.onTap,
    this.action,
    this.statusTag,
    this.offlineUnavailable = false,
  });

  final CatalogEntry entry;
  final VoidCallback onTap;

  /// Optional top-right overlay (e.g. a heart or delete button). `null` = none.
  final Widget? action;

  /// Optional bottom-left overlay tag (e.g. a proposal status pill). Kept out of the
  /// top row so a long label never collides with the difficulty badge or [action].
  final Widget? statusTag;

  /// When true, the cover is dimmed and a "not available offline" badge is shown —
  /// the app is offline and this favorite has no cached bytes (change:
  /// add-offline-score-cache).
  final bool offlineUnavailable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: CymbraColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 11,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _CoverArt(entry: entry),
                  if (offlineUnavailable)
                    Positioned.fill(
                      child: ColoredBox(
                        color: Colors.black.withValues(alpha: 0.4),
                      ),
                    ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: DifficultyBadge(level: entry.level, l10n: l10n),
                  ),
                  if (action != null)
                    Positioned(top: 4, right: 4, child: action!),
                  // Daily-access mark (change: add-score-daily-access-rewards):
                  // "open today" / lock+cost, left of the action so it never
                  // collides with the heart; nothing when the gate is off.
                  if (entry.catalogId != null)
                    Positioned(
                      top: 12,
                      right: action != null ? 48 : 10,
                      child: CatalogAccessMark(catalogId: entry.catalogId!),
                    ),
                  if (offlineUnavailable)
                    Positioned(
                      bottom: 8,
                      left: 10,
                      child: _OfflineUnavailableBadge(l10n: l10n),
                    )
                  else if (statusTag != null)
                    Positioned(bottom: 8, left: 10, child: statusTag!)
                  // Teaser audition (change: add-score-daily-access-rewards): a
                  // secondary control like the trophy — hear the piece BEFORE
                  // spending a free open; the card's main tap still opens it.
                  else if (entry.hasPreview && entry.catalogId != null)
                    Positioned(
                      bottom: 8,
                      left: 10,
                      child: _PreviewPill(catalogId: entry.catalogId!),
                    ),
                  // Leaderboard badge — only for an accepted catalog score (the
                  // only kind with a shared board). Shows a bare trophy, plus the
                  // player's best rank across the two modes when they're ranked; a
                  // tap opens the same board widget as the pre-play view.
                  if (entry.catalogId != null)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: _LeaderboardBadge(
                        catalogId: entry.catalogId!,
                        title: entry.displayTitle(l10n),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.displayTitle(l10n),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: CymbraColors.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                    if (entry.displayComposer(l10n) case final composer
                        when composer.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        composer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: CymbraColors.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    // The score's instrument (change: add-drums-access) — a
                    // mixed listing stays legible at a glance. An unknown
                    // instrument shows nothing (no placeholder).
                    if (entry.instrument case final instrument?) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            instrument == ScoreInstrument.percussion
                                ? Icons.music_note
                                : Icons.piano,
                            size: 12,
                            color: CymbraColors.outline,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              instrument.localizedLabel(l10n),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: CymbraColors.outline,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_attributionLine(entry, l10n)
                        case final attribution?) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.cloud_outlined,
                            size: 12,
                            color: CymbraColors.outline,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              attribution,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: CymbraColors.outline,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small "not available offline" pill (cloud-off icon + label) overlaid on a
/// favorite whose bytes aren't cached while the app is offline.
class _OfflineUnavailableBadge extends StatelessWidget {
  const _OfflineUnavailableBadge({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: l10n.libraryNotAvailableOffline,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 13, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              l10n.libraryNotAvailableOffline,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A deterministic generated cover for a score (no artwork exists). It is seeded
/// from the title+composer (stable across re-crawls) and, when the catalog has
/// backfilled facets, *reflects the piece*: the central glyph is its fastest note
/// value (♩/♪/♬), the sound-wave's frequency follows the tempo and its amplitude
/// the ambitus, and eighth/sixteenth glyphs appear only when the piece really has
/// them. The gradient is tinted toward the difficulty colour, and the time
/// signature / key accidentals sit as a watermark. Without facets it falls back
/// to the difficulty + seed.
class _CoverArt extends StatelessWidget {
  const _CoverArt({required this.entry});

  final CatalogEntry entry;

  static const List<List<Color>> _gradients = [
    [Color(0xFF3B1E6E), Color(0xFF7C3AED)], // purple
    [Color(0xFF0B3D4A), Color(0xFF03C6B2)], // teal
    [Color(0xFF10233F), Color(0xFF5B9DFF)], // blue
    [Color(0xFF4A1D3F), Color(0xFFE05299)], // magenta
    [Color(0xFF123A2C), Color(0xFF4EDEA3)], // green
    [Color(0xFF3A2A12), Color(0xFFFFB454)], // amber
    [Color(0xFF241645), Color(0xFF44E2CD)], // indigo->teal
    [Color(0xFF3A1220), Color(0xFFFF6B6B)], // rose
  ];

  @override
  Widget build(BuildContext context) {
    // Seed on the ORIGINAL title+composer so the cover does not change with the
    // app's language, and so the cover is stable even if a re-crawl changes
    // the row id (idea 1).
    final seed = '${entry.title}|${entry.composer}'.hashCode;
    final base = _gradients[seed.abs() % _gradients.length];
    // Tint the accent stop toward the difficulty colour (idea 3).
    final accent = Color.lerp(base[1], scoreLevelColor(entry.level), 0.35)!;
    final intensity = switch (entry.level) {
      PracticeLevel.beginner => 0,
      PracticeLevel.intermediate => 1,
      PracticeLevel.advanced => 2,
    };
    final ambitus = (entry.lowestMidi != null && entry.highestMidi != null)
        ? entry.highestMidi! - entry.lowestMidi!
        : null;
    return CustomPaint(
      painter: _CoverPainter(
        seed: seed,
        colors: [base[0], accent],
        intensity: intensity,
        minNoteValue: entry.minNoteValue,
        tempoBpm: entry.tempoBpm,
        noteCount: entry.noteCount,
        ambitus: ambitus,
        timeSig: entry.timeSig ?? '',
        keyFifths: entry.keyFifths ?? 0,
      ),
      // Central glyph = the fastest note value (idea 2); ♪ when unknown.
      child: Center(
        child: Text(
          _valueGlyph(entry.minNoteValue),
          style: TextStyle(
            fontSize: 60,
            color: Colors.white.withValues(alpha: 0.18),
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// The note-value glyph for the fastest note (power-of-two denominator): ♩ for a
/// quarter or slower, ♪ for eighths, ♬ for sixteenths and faster; ♪ when unknown.
String _valueGlyph(int? minNoteValue) => switch (minNoteValue) {
  null => '♪',
  final v when v <= 4 => '♩',
  8 => '♪',
  _ => '♬',
};

/// One sine layer of the generated cover wave (bundled so `_wave` stays within
/// the parameter budget).
typedef _WaveSpec = ({
  double baseY,
  double amp,
  double freq,
  double phase,
  double opacity,
  double stroke,
});

class _CoverPainter extends CustomPainter {
  _CoverPainter({
    required this.seed,
    required this.colors,
    required this.intensity,
    required this.minNoteValue,
    required this.tempoBpm,
    required this.noteCount,
    required this.ambitus,
    required this.timeSig,
    required this.keyFifths,
  });

  final int seed;
  final List<Color> colors;
  final int intensity;
  final int? minNoteValue;
  final int? tempoBpm;
  final int? noteCount;
  final int? ambitus;
  final String timeSig;
  final int keyFifths;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    _paintBackground(canvas, size, rng);
    final wave = _paintWaves(canvas, size, rng);
    _paintGlyphs(canvas, size, rng, wave.baseY, wave.amp);
    _paintWatermark(canvas, size);
  }

  /// Gradient fill + soft blurred blobs.
  void _paintBackground(Canvas canvas, Size size, math.Random rng) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect),
    );
    for (var i = 0; i < 4; i++) {
      final c = Offset(
        rng.nextDouble() * size.width,
        rng.nextDouble() * size.height,
      );
      final r = size.shortestSide * (0.18 + rng.nextDouble() * 0.22);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = Colors.white.withValues(
            alpha: 0.05 + rng.nextDouble() * 0.06,
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    }
  }

  /// Sound-wave: frequency ← tempo, amplitude ← ambitus, plus a difficulty
  /// "energy" boost so harder pieces visibly read busier — taller, thicker, and
  /// with extra harmonics (idea B + the difficulty overlay). Falls back to the
  /// difficulty alone when facets are absent. Returns the base line + amplitude
  /// so the glyph band can sit above it.
  ({double baseY, double amp}) _paintWaves(
    Canvas canvas,
    Size size,
    math.Random rng,
  ) {
    final baseY = size.height * (0.55 + rng.nextDouble() * 0.18);
    final freq = tempoBpm != null
        ? (tempoBpm! / 40).clamp(1.5, 8.0)
        : 2.0 + intensity;
    final ampFrac = ambitus != null
        ? (0.04 + ambitus! / 520).clamp(0.04, 0.13)
        : 0.05 + 0.035 * intensity;
    // Difficulty overlay: ×1.0 / ×1.15 / ×1.3 for beginner / intermediate / advanced.
    final energy = 1.0 + 0.15 * intensity;
    final amp = size.height * ampFrac * energy;
    final phase = rng.nextDouble() * math.pi * 2;
    _wave(canvas, size, (
      baseY: baseY,
      amp: amp,
      freq: freq,
      phase: phase,
      opacity: 0.16 + 0.05 * intensity,
      stroke: 2.0 + 0.4 * intensity,
    ));
    // Second harmonic for advanced pieces (always) or dense ones.
    if (intensity >= 2 || (noteCount != null && noteCount! > 220)) {
      _wave(canvas, size, (
        baseY: baseY,
        amp: amp * 0.55,
        freq: freq * 2,
        phase: phase + 1.0,
        opacity: 0.11 + 0.03 * intensity,
        stroke: 1.3,
      ));
    }
    // A third, faint fast ripple for the busiest (advanced) pieces.
    if (intensity >= 2) {
      _wave(canvas, size, (
        baseY: baseY,
        amp: amp * 0.3,
        freq: freq * 3,
        phase: phase + 2.2,
        opacity: 0.09,
        stroke: 1.0,
      ));
    }
    return (baseY: baseY, amp: amp);
  }

  /// Fast-note glyphs, laid in evenly-spaced columns (small seeded jitter) so
  /// they never overlap; each sits in the band above the wave. With facets, only
  /// when the piece really has eighths (♫)/sixteenths (♬); else a difficulty proxy.
  void _paintGlyphs(
    Canvas canvas,
    Size size,
    math.Random rng,
    double baseY,
    double amp,
  ) {
    final (fastGlyph, noteGlyphs) = _glyphChoice();
    for (var i = 0; i < noteGlyphs; i++) {
      final t = noteGlyphs == 1 ? 0.5 : (i + 0.5) / noteGlyphs;
      final x =
          size.width * (0.14 + 0.72 * t) +
          (rng.nextDouble() - 0.5) * size.width * 0.05;
      final y = baseY - amp - size.height * (0.12 + rng.nextDouble() * 0.10);
      _glyph(
        canvas,
        Offset(x, y),
        14 + rng.nextDouble() * 5,
        fastGlyph,
        0.18 + rng.nextDouble() * 0.08,
      );
    }
  }

  /// The fast-note glyph + how many to draw, from the facets (or difficulty).
  (String, int) _glyphChoice() {
    if (minNoteValue == null) {
      return (intensity >= 1 ? '♫' : '♪', (1 + intensity).clamp(1, 4));
    }
    if (minNoteValue! < 8) return ('', 0); // only quarters/slower — no motif
    return (
      minNoteValue! >= 16 ? '♬' : '♫',
      noteCount != null
          ? (noteCount! / 160).clamp(1, 4).round()
          : 1 + intensity,
    );
  }

  /// Watermark: time signature + key accidentals bottom-right (idea 5).
  void _paintWatermark(Canvas canvas, Size size) {
    final marks = <String>[];
    if (timeSig.isNotEmpty && timeSig != '/') marks.add(timeSig);
    if (keyFifths != 0) {
      marks.add((keyFifths > 0 ? '♯' : '♭') * keyFifths.abs().clamp(1, 7));
    }
    if (marks.isEmpty) return;
    _text(
      canvas,
      marks.join('  '),
      Offset(size.width - 10, size.height - 8),
      11,
      0.28,
      TextAlign.right,
    );
  }

  void _wave(Canvas c, Size size, _WaveSpec w) {
    final path = Path()..moveTo(0, w.baseY);
    for (double x = 0; x <= size.width; x += 6) {
      final y =
          w.baseY +
          math.sin(x / size.width * math.pi * 2 * w.freq + w.phase) * w.amp;
      path.lineTo(x, y);
    }
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w.stroke
        ..color = Colors.white.withValues(alpha: w.opacity),
    );
  }

  void _glyph(
    Canvas c,
    Offset pos,
    double fontSize,
    String glyph,
    double opacity,
  ) {
    if (glyph.isEmpty) return;
    final tp = TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          fontSize: fontSize,
          color: Colors.white.withValues(alpha: opacity),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, pos - Offset(tp.width / 2, tp.height / 2));
  }

  /// Bottom/right-anchored watermark text.
  void _text(
    Canvas c,
    String s,
    Offset anchor,
    double fontSize,
    double opacity,
    TextAlign align,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: Colors.white.withValues(alpha: opacity),
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, anchor - Offset(tp.width, tp.height));
  }

  @override
  bool shouldRepaint(_CoverPainter old) =>
      old.seed != seed ||
      old.colors != colors ||
      old.intensity != intensity ||
      old.minNoteValue != minNoteValue ||
      old.tempoBpm != tempoBpm ||
      old.noteCount != noteCount ||
      old.ambitus != ambitus ||
      old.timeSig != timeSig ||
      old.keyFifths != keyFifths;
}

/// The compact leaderboard badge on a catalog score card (change: add-play-
/// leaderboards): a trophy, plus the player's best rank across the two modes when
/// they are ranked. Isolated as a `ConsumerWidget` so the card stays stateless; it
/// asks [MyStandings] for its piece (coalesced into one batch RPC per frame) and
/// reads only its own entry. A tap opens the shared board widget for the piece,
/// initialised on the mode that produced the best rank.
/// "▶ Extrait / ■ Stop" pill: plays the piece's server-rendered teaser once (never
/// the MusicXML, never a free open); greyed once the server said none exists.
class _PreviewPill extends ConsumerWidget {
  const _PreviewPill({required this.catalogId});

  final String catalogId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final playback = ref.watch(scorePreviewPlaybackProvider);
    final playing = playback.playingId == catalogId;
    final loading = playback.loadingId == catalogId;
    final missing = playback.missing.contains(catalogId);
    final color = missing ? CymbraColors.outline : CymbraColors.onSurface;
    return GestureDetector(
      key: Key('score-preview-$catalogId'),
      behavior: HitTestBehavior.opaque,
      onTap: missing
          ? null
          : () => unawaited(
              ref.read(scorePreviewPlaybackProvider.notifier).toggle(catalogId),
            ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const SizedBox.square(
                  dimension: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  playing ? Icons.stop : Icons.play_arrow,
                  size: 14,
                  color: color,
                ),
              const SizedBox(width: 4),
              Text(
                playing || loading
                    ? l10n.catalogPreviewStop
                    : l10n.catalogPreviewPlay,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaderboardBadge extends ConsumerWidget {
  const _LeaderboardBadge({required this.catalogId, required this.title});

  final String catalogId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Request this piece's standing (idempotent + batched); watch only our entry.
    ref.read(myStandingsProvider.notifier).request(catalogId);
    final standing = ref.watch(myStandingsProvider.select((m) => m[catalogId]));
    // No badge unless the board is worth opening — the server omits pieces with an
    // empty board, so `null` here means "no entries yet" (or not loaded): show
    // nothing rather than tempt a click that leads to an empty board. `rank == 0`
    // means the caller is not ranked but others are (a bare trophy).
    if (standing == null) return const SizedBox.shrink();
    final ranked = standing.rank > 0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showLeaderboard(
        context,
        scoreId: catalogId,
        title: title,
        initialMode: standing.mode,
      ),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: ranked ? 8 : 6, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events, size: 15, color: Color(0xFFF4C542)),
            if (ranked) ...[
              const SizedBox(width: 3),
              Text(
                '#${standing.rank}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
