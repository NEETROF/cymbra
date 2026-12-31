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

import '../courses/course_manifest.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../services/course_catalog_service.dart';
import '../state/course_completion_notifier.dart';
import '../state/daily_session.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/lesson_frame.dart' show drawnFormatOf;
import '../widgets/lesson_path_staff.dart';
import '../widgets/session_panel.dart';
import '../widgets/session_paper.dart' show LessonRank;
import 'lesson_player_screen.dart';
import 'open_activity.dart';

/// One unit of the path: its listings in catalogue order, sharing a slug and
/// an inline-i18n title.
typedef PathUnit = ({
  String slug,
  InlineText title,
  List<CourseListing> lessons,
});

/// Groups [listings] (already in catalogue order) into units, preserving
/// order. Listings without a unit fall back to grouping by level, so a
/// pre-unit catalogue still renders a sensible path.
List<PathUnit> pathUnitsOf(List<CourseListing> listings) {
  final units = <String, List<CourseListing>>{};
  for (final l in listings) {
    final slug = l.unit.isNotEmpty ? l.unit : 'level:${l.level}';
    (units[slug] ??= []).add(l);
  }
  return [
    for (final e in units.entries)
      (slug: e.key, title: e.value.first.unitTitle, lessons: e.value),
  ];
}

/// The learning path: every lesson is a note on one long staff, checked when
/// done, and today's session waits below. The order guides, it never locks: every
/// note opens its lesson.
///
/// Drawings: `Refonte-parcours-*`, `Refonte-seance-*`.
class LearningPathScreen extends StatelessWidget {
  const LearningPathScreen({super.key});

  @override
  Widget build(BuildContext context) => const RedesignTheme(
    child: Scaffold(key: Key('path-screen'), body: _Path()),
  );
}

class _Path extends ConsumerWidget {
  const _Path();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final courses = ref.watch(coursesProvider);
    final listings = courses.valueOrNull ?? const <CourseListing>[];
    final completed = ref.watch(
      courseCompletionProvider.select((s) => s.completed),
    );
    if (listings.isEmpty) {
      return SafeArea(
        child: Column(
          children: [
            const _Title(subtitle: ''),
            Expanded(
              child: Center(
                child: courses.isLoading
                    ? const CircularProgressIndicator()
                    : Icon(
                        Icons.school_outlined,
                        size: 40,
                        color: context.tokens.mutedText,
                      ),
              ),
            ),
          ],
        ),
      );
    }
    final units = [
      for (final unit in pathUnitsOf(listings))
        PathStaffUnit(
          slug: unit.slug,
          title: resolveInline(unit.title, lang),
          lessons: [
            for (final lesson in unit.lessons)
              (
                id: lesson.id,
                title: resolveInline(lesson.title, lang),
                done: completed.contains(lesson.id),
              ),
          ],
        ),
    ];
    final next = listings.where((l) => !completed.contains(l.id)).firstOrNull;
    final session = ref.watch(dailySessionProvider);
    LessonRank rankOf(CourseListing lesson) {
      for (final unit in units) {
        final index = unit.lessons.indexWhere((l) => l.id == lesson.id);
        if (index >= 0) return (number: index + 1, unit: unit.title);
      }
      return (number: 1, unit: '');
    }

    final playsPiece =
        next != null &&
        (ref
                .watch(courseManifestProvider(next.id))
                .valueOrNull
                ?.blocks
                .any((b) => b is PieceBlock) ??
            false);
    final done = listings.where((l) => completed.contains(l.id)).length;
    void open(String id) => openLessonPlayer(context, id);

    final (side, end) = switch (drawnFormatOf(context)) {
      DeviceClass.phone => (16.0, 8.0),
      DeviceClass.tablet => (28.0, 24.0),
      DeviceClass.desktop => (32.0, 32.0),
    };
    final larger = MediaQuery.textScalerOf(context).scale(10) / 10;
    final compact = context.metrics.compact;
    final inset = MediaQuery.paddingOf(context).right;
    return SafeArea(
      bottom: false,
      // The staff goes on to the edge of the screen.
      right: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final height = constraints.maxHeight;
          final (panel, bottom) = compact
              ? ((height * .382).clamp(134.0, 168.0), 14.0)
              : (
                  (height * .362).clamp(270.0, 336.0),
                  (height * .042).clamp(24.0, 40.0),
                );
          final least = ((compact ? 212.0 : 435.0) + panel) * larger + bottom;
          return SingleChildScrollView(
            physics: height >= least
                ? const NeverScrollableScrollPhysics()
                : null,
            child: SizedBox(
              height: height >= least ? height : least,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Title(
                    subtitle: next == null
                        ? l10n.pathAllDone
                        : playsPiece
                        ? l10n.pathIntroPiece(done)
                        : l10n.pathIntro(done),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: side),
                      child: LessonPathStaff(
                        units: units,
                        nextId: next?.id,
                        onOpen: open,
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(side, 0, end + inset, bottom),
                    child: SizedBox(
                      height: panel * larger,
                      child: session == null
                          ? null
                          : SessionPanel(
                              session: session,
                              rankOf: rankOf,
                              onOpen: (activity) =>
                                  openActivity(context, ref, activity),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The name of the page and what is done.
class _Title extends StatelessWidget {
  const _Title({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final title = Semantics(
      header: true,
      child: Text(
        l10n.pathTitle,
        style: context.type.title(
          compact ? TitleSize.s24 : TitleSize.s42,
          weight: FontWeight.w800,
        ),
      ),
    );
    final under = Text(
      subtitle,
      style: context.type.muted(
        compact ? TextSize.s13 : TextSize.s17,
        weight: FontWeight.w500,
      ),
    );
    final inset = MediaQuery.paddingOf(context).right;
    return Padding(
      padding: switch (drawnFormatOf(context)) {
        DeviceClass.phone => EdgeInsets.fromLTRB(16, 4, 16 + inset, 0),
        DeviceClass.tablet => EdgeInsets.fromLTRB(28, 18, 28 + inset, 0),
        DeviceClass.desktop => EdgeInsets.fromLTRB(32, 26, 32 + inset, 0),
      },
      child: Row(
        children: [
          if (compact) ...[
            title,
            const SizedBox(width: Gaps.xl),
            Expanded(child: under),
          ] else
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, under],
              ),
            ),
        ],
      ),
    );
  }
}
