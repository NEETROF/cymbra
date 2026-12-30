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

import '../l10n/gen/app_localizations.dart';
import '../notation/opening_notes.dart';
import '../painters/opening_notes_painter.dart';
import '../theme/cymbra_tokens.dart';

/// The first notes of a piece on ivory paper, at the size its parent gives.
///
/// Drawings: `Refonte-catalogue-*`, `Refonte-batterie-catalogue-*`,
/// `Refonte-accueil-provisoire-*`; without notes, `Refonte-catalogue-simple-*`
/// and `Refonte-batterie-catalogue-simple-*`; as played,
/// `Refonte-lecon-morceau-avant-*`, `Refonte-parcours-morceau-*`.
class OpeningStaff extends StatefulWidget {
  const OpeningStaff({
    super.key,
    required this.openingNotes,
    required this.drums,
    this.timeSignature,
    this.title,
    this.space = 8.2,
    this.radius = 18,
    this.atMost,
    this.asPlayed = false,
  });

  /// The text sent with the piece. Absent, unreadable or of an unknown version,
  /// the staff stays empty.
  final String? openingNotes;

  /// Which staff to draw when the notes are not known.
  final bool drums;

  /// Metre of the empty staff, such as `3/4`; left out when unknown.
  final String? timeSignature;

  /// Names the piece aloud. `null` when the words next to it already do.
  final String? title;

  /// Distance between two lines of the piano staff.
  final double space;
  final double radius;

  /// For a narrow paper: only this many signs of a melody, well apart. A rest, a
  /// note, the notes under one beam and a bar line count for one each.
  final int? atMost;

  /// See [OpeningNotesPainter.asPlayed].
  final bool asPlayed;

  @override
  State<OpeningStaff> createState() => _OpeningStaffState();
}

class _OpeningStaffState extends State<OpeningStaff> {
  // Read once per text, not at every frame of a scroll.
  late OpeningNotes _opening = _read();

  OpeningNotes _read() =>
      OpeningNotes.tryParse(widget.openingNotes) ??
      OpeningNotes.plain(
        drums: widget.drums,
        timeSignature: widget.timeSignature,
      );

  @override
  void didUpdateWidget(OpeningStaff old) {
    super.didUpdateWidget(old);
    if (old.openingNotes != widget.openingNotes ||
        old.drums != widget.drums ||
        old.timeSignature != widget.timeSignature) {
      _opening = _read();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.tokens.onPaper;
    final staff = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: ColoredBox(
        color: ink.paper,
        child: CustomPaint(
          size: Size.infinite,
          painter: OpeningNotesPainter(
            opening: _opening,
            space: widget.space,
            atMost: widget.atMost,
            asPlayed: widget.asPlayed,
            colors: (
              staff: CymbraTokens.staffLine,
              barline: const Color(0xFF8D8478),
              ink: ink.text,
              stem: const Color(0xFF4A4252),
              rightHand: ink.rightHand,
              leftHand: ink.leftHand,
            ),
          ),
        ),
      ),
    );
    final title = widget.title;
    if (title == null) return ExcludeSemantics(child: staff);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      image: true,
      label: _opening.hasNotes
          ? l10n.openingNotesOf(title)
          : l10n.openingNotesUnknown(title),
      child: staff,
    );
  }
}
