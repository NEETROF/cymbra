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
import '../theme/cymbra_type.dart';
import 'text_height.dart';

/// One line that says where something stands: as wide as its place on a phone, a pill
/// elsewhere. With an [action] the whole of it is a button, in the soft accent.
///
/// Drawings: `Refonte-profil-synchro-*`.
class StatusLine extends StatelessWidget {
  const StatusLine({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    this.note,
    this.action,
    this.onPressed,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  /// A second, quieter line.
  final String? note;

  /// The word of the button, with what it does.
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final size = compact ? TextSize.s14 : TextSize.s15;
    final texts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: isTextEnlarged(context) ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.text(size, weight: FontWeight.w600, height: 1.25),
        ),
        if (note case final note?)
          Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.muted(TextSize.s13, height: 1.25),
          ),
      ],
    );
    final line = Material(
      color: action == null ? tokens.surface : tokens.accentSoft,
      shape: compact
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))
          : const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 44 : 48),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
            child: Row(
              mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
              spacing: compact ? 10 : 12,
              children: [
                Icon(icon, size: compact ? 22 : 24, color: iconColor),
                compact ? Expanded(child: texts) : Flexible(child: texts),
                if (action case final action?)
                  Text(
                    action,
                    style: context.type.text(
                      size,
                      weight: FontWeight.w700,
                      color: tokens.accent,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(liveRegion: true, button: action != null, child: line),
    );
  }
}
