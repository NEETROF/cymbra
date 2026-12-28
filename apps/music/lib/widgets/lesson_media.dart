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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'lesson_frame.dart';

/// An image of a lesson under its title. When it cannot be shown, and for a
/// video, which the app does not play, a quiet sign takes its place: a lesson
/// never stops on a picture.
///
/// Drawings: `Refonte-lecon-image-*`, `Refonte-lecon-video-*`.
class LessonMedia extends StatelessWidget {
  const LessonMedia({super.key, required this.caption, this.url = ''});

  const LessonMedia.video({super.key, required this.caption}) : url = null;

  /// Null for a video.
  final String? url;
  final String caption;

  @override
  Widget build(BuildContext context) => LessonFrame(
    prompt: caption,
    body: Builder(
      builder: (context) {
        final placeholder = Center(
          child: Icon(
            url == null ? Icons.play_circle_outline : Icons.image_outlined,
            size: 56,
            color: context.tokens.mutedText,
          ),
        );
        final compact = context.metrics.compact;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            Gaps.xxl,
            Gaps.sm,
            Gaps.xxl,
            compact ? 62 : 104,
          ),
          child: switch (url) {
            final url? when url.isNotEmpty => Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => placeholder,
            ),
            _ => placeholder,
          },
        );
      },
    ),
  );
}
