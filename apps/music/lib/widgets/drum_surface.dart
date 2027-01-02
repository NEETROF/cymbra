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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../components/player_controls.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/drum_cascade_painter.dart';
import '../painters/drum_highway_painter.dart';
import '../painters/drum_kit_art.dart';
import '../painters/drum_surface_painter.dart';
import '../state/drum_kit.dart';
import '../state/player_data.dart';
import '../theme/cymbra_type.dart';
import '../theme/play_palette.dart';
import 'kit_piece_labels.dart';
import 'live_score.dart';

/// The drawn kit a drum piece is played on, alone under the staff, or with the
/// strokes falling onto it (cascade and stage).
///
/// Drawings: `Refonte-batterie-cascade-*`, `Refonte-batterie-scene-*`,
/// `Refonte-batterie-grand-kit-*`, `Refonte-batterie-portee-*`,
/// `Refonte-batterie-debout-*`.
class DrumSurface extends StatelessWidget {
  const DrumSurface({
    super.key,
    required this.data,
    required this.nowMs,
    required this.flash,
    required this.pulse,
    required this.onDown,
    required this.onUp,
  });

  /// The area that is struck, for tests and touches.
  static const surfaceKey = Key('drum-kit-surface');

  final PlayerData data;

  /// The clock the strokes of [data] were stamped with.
  final int Function() nowMs;

  /// Runs while a struck piece stays lit.
  final Animation<double> flash;

  /// Turns while the piece waits for a stroke.
  final Animation<double> pulse;

  /// A touch on the kit, with the geometry it was drawn with.
  final void Function(PointerDownEvent event, DrumKitArt art) onDown;
  final void Function(PointerEvent event) onUp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = PlayPalette.of(context);
    final phone = context.isPhoneLayout;
    final staff = data.mode == RenderMode.staff;
    final lanes = data.presentedDrumLanes;
    final labels = [for (final lane in lanes) kitPieceLabel(l10n, lane)];
    final style = context.type.text(TextSize.s15, weight: FontWeight.w600);
    final multiVoice = spansMultipleVoices(data.notes);

    // Made at every frame of its two clocks: it carries the time of the clock,
    // on which the light of a struck piece fades, whether the piece runs or
    // not.
    DrumKitPaint kit() => DrumKitPaint(
      palette: palette,
      struck: data.struckSurfacesMs,
      nowMs: nowMs().toDouble(),
      expected: data.expectedDrumSurfaces,
      waitPulse: data.awaitsNote
          ? 0.5 - 0.5 * math.cos(2 * math.pi * pulse.value)
          : 0,
      playable: data.playableDrumSurfaces,
      labels: labels,
      kickLabel: l10n.kitPieceKick,
      labelStyle: style,
    );
    CustomPainter painter() {
      if (staff) {
        return DrumKitPainter(
          lanes: lanes,
          state: kit(),
          hasKick: data.hasKickPedal,
        );
      }
      final surface = DrumSurfaceData(
        lanes: lanes,
        notes: data.visibleNotes,
        elapsedMs: data.referenceMs,
        kit: kit(),
        hasKick: data.hasKickPedal,
        multiVoice: multiVoice,
        measureStartMs: data.measureStartMs,
        beatsMs: data.tempo.beatsMs,
        writtenMeasureOf: data.writtenMeasureOf,
        speed: data.speed,
        gapMs: data.onsetGapMs ?? 0,
        measureLabel: l10n.measureSelectOne,
        openLabel: l10n.drumOpenStroke,
      );
      return data.mode == RenderMode.stage
          ? DrumHighwayPainter(surface)
          : DrumCascadePainter(surface);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final narrow = size.width < kNarrowWidth;
        final art = switch (painter()) {
          final DrumSurfacePainter p => p.kitArtFor(size),
          final DrumKitPainter p => p.artFor(size),
          _ => throw StateError('no kit'),
        };
        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                key: surfaceKey,
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) => onDown(event, art),
                onPointerUp: onUp,
                onPointerCancel: onUp,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([flash, pulse]),
                    builder: (context, _) => CustomPaint(
                      key: const Key('drum-kit'),
                      painter: painter(),
                      size: size,
                    ),
                  ),
                ),
              ),
            ),
            // On a narrow view the bar shows it.
            if (!phone && !data.armed && !narrow)
              Positioned(
                left: 28,
                top: staff ? 34 : 9,
                child: LiveScore(
                  size: staff ? LiveScoreSize.staff : LiveScoreSize.surface,
                ),
              ),
            // A large kit takes the whole width of a phone.
            if (!staff && !(phone && art.isLarge))
              _legend(l10n, palette, phone: phone, art: art, narrow: narrow),
          ],
        );
      },
    );
  }

  /// The hands and the foot have one colour each, whatever the piece.
  Widget _legend(
    AppLocalizations l10n,
    PlayPalette palette, {
    required bool phone,
    required DrumKitArt art,
    required bool narrow,
  }) {
    // A row on the right crosses the last columns of a wide kit: the legend
    // then goes under the score, or in its place when the bar shows the score.
    // A narrow cascade keeps the row for up to four pieces, over the wide gap
    // between the columns of the two sides.
    final aside = !phone && (narrow ? art.isLarge : art.lanes.length > 3);
    final between =
        narrow && !phone && !aside && data.mode == RenderMode.synthesia;
    return Positioned(
      left: aside
          ? 28
          : between
          ? art.size.width * 0.46 - ColorLegend.backingInsets.left
          : null,
      top: aside && !narrow
          ? 136
          : phone
          ? 4
          : 20 - (between ? ColorLegend.backingInsets.top : 0),
      right: aside || between ? null : (phone ? 8 : 28),
      child: IgnorePointer(
        child: ColorLegend(
          direction: aside ? Axis.vertical : Axis.horizontal,
          // The strokes of the foot pass there.
          backing: between ? palette.background : null,
          entries: [
            (palette.rightHand, l10n.drumLegendHands),
            if (data.hasKickPedal) (palette.kick, l10n.drumLegendFoot),
          ],
        ),
      ),
    );
  }
}
