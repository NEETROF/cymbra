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

import '../components/buttons.dart';
import '../components/cards.dart';
import '../courses/course_manifest.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/course_catalog_service.dart';
import '../theme/app_theme.dart' show ButtonSize;
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'lesson_staff.dart';

/// The next lesson on paper: its name, what it teaches, its first notes.
///
/// Drawings: `Refonte-parcours-*`.
class LessonPathPanel extends ConsumerWidget {
  const LessonPathPanel({
    super.key,
    required this.listing,
    required this.unit,
    required this.number,
    required this.done,
    required this.onOpen,
  });

  final CourseListing listing;

  /// Name of the unit, and rank of the lesson in it, from 1.
  final String unit;
  final int number;

  /// Whether the lesson was already taken.
  final bool done;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    // The summary and the notes come with the lesson; the panel is complete
    // without them.
    final lesson = ref.watch(courseManifestProvider(listing.id)).valueOrNull;
    final staff = lesson?.blocks.whereType<StaffBlock>().firstOrNull;
    final summary = resolveInline(lesson?.summary ?? const {}, lang);
    return PaperSurface(
      child: Builder(
        builder: (context) {
          final compact = context.metrics.compact;
          return Padding(
            padding: compact
                ? const EdgeInsets.fromLTRB(18, 14, 0, 16)
                : const EdgeInsets.fromLTRB(32, 30, 0, 30),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.pathLessonOf(number, unit),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.muted(
                          compact ? TextSize.s12 : TextSize.s15,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        resolveInline(listing.title, lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.title(
                          compact ? TitleSize.s24 : TitleSize.s42,
                          weight: FontWeight.w800,
                        ),
                      ),
                      Expanded(
                        child: compact
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(top: Gaps.sm),
                                child: SizedBox(
                                  width: 440,
                                  child: Text(
                                    summary,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.type.muted(
                                      TextSize.s18,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      ButtonScale(
                        size: compact ? ButtonSize.medium : ButtonSize.large,
                        child: FilledButton.icon(
                          key: const Key('path-start'),
                          onPressed: onOpen,
                          icon: Icon(done ? Icons.replay : Icons.play_arrow),
                          label: Text(done ? l10n.pathReplay : l10n.pathStart),
                        ),
                      ),
                    ],
                  ),
                ),
                if (staff != null)
                  Expanded(
                    child: ExcludeSemantics(
                      child: LessonStaff(
                        clef: staff.clef,
                        keyFifths: staff.keyFifths,
                        time: staff.time,
                        elements: staff.elements,
                        labels: staff.labels,
                        scale: LessonStaffScale.excerpt,
                        onBeats: true,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
