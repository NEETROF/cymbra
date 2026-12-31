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

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/daily_session.dart';
import 'lesson_player_screen.dart';
import 'open_area.dart';
import 'open_score.dart';

/// Opens an activity of today's session (change: add-music-daily-session). It
/// ticks itself once done, wherever it was opened from.
void openActivity(
  BuildContext context,
  WidgetRef ref,
  SessionActivity activity,
) {
  switch (activity) {
    case LessonActivity(:final lesson):
      openLessonPlayer(context, lesson.id);
    case ReviewActivity(:final lesson):
      openLessonReview(context, lesson.id);
    case PieceActivity(:final piece):
      unawaited(
        openScore(
          context,
          ref,
          piece.entry,
          onBrowse: ({required mine}) =>
              browseCatalogue(context, ref, mine: mine),
        ),
      );
  }
}
