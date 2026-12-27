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

import '../painters/kit_piece_picture.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// A piece of the kit to work on or to leave out, and a button to keep only it.
///
/// Drawings: `Refonte-batterie-reglages-jouer-*`.
class KitPieceRow extends StatelessWidget {
  const KitPieceRow({
    super.key,
    required this.shape,
    required this.label,
    required this.checked,
    required this.onToggle,
    required this.onlyLabel,
    required this.onlySemanticLabel,
    required this.onOnly,
  });

  final KitPieceShape shape;
  final String label;
  final bool checked;

  /// Null for a piece the kit does not have.
  final VoidCallback? onToggle;
  final String onlyLabel;
  final String onlySemanticLabel;
  final VoidCallback? onOnly;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final enabled = onToggle != null;
    final size = compact ? 22.0 : 26.0;
    return SizedBox(
      height: compact ? 44 : 56,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              checked: checked,
              enabled: enabled,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: Row(
                  children: [
                    Opacity(
                      opacity: checked ? 1 : .35,
                      child: CustomPaint(
                        size: Size(compact ? 37 : 44, compact ? 44 : 56),
                        painter: KitPiecePicture(shape),
                      ),
                    ),
                    SizedBox(width: compact ? 9 : 12),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.text(
                          compact ? TextSize.s13 : TextSize.s16,
                          weight: compact ? FontWeight.w600 : FontWeight.w700,
                          color: checked ? tokens.text : tokens.mutedText,
                        ),
                      ),
                    ),
                    SizedBox.square(
                      dimension: size,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: checked ? tokens.accent : null,
                          border: checked
                              ? null
                              : Border.all(
                                  color: enabled
                                      ? tokens.mutedText
                                      : tokens.line,
                                  width: 2,
                                ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: checked
                            ? Icon(
                                Icons.check,
                                size: compact ? 16 : 20,
                                color: tokens.onAccent,
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: Gaps.xl),
          SizedBox(
            width: 72,
            child: TextButton(
              style: _quietStyle(context),
              onPressed: onOnly,
              child: Text(onlyLabel, semanticsLabel: onlySemanticLabel),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet button whose word lines up with the edge of the panel.
class PanelLink extends StatelessWidget {
  const PanelLink({
    super.key,
    required this.label,
    required this.onPressed,
    this.bottom = 0,
  });

  /// Room under the word, to line it up with a title higher than the button.
  final double bottom;

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    style: _quietStyle(context),
    onPressed: onPressed,
    child: Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Text(label),
    ),
  );
}

ButtonStyle _quietStyle(BuildContext context) => ButtonStyle(
  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
  textStyle: WidgetStatePropertyAll(
    context.metrics.compact
        ? context.type.text(TextSize.s12, weight: FontWeight.w600)
        : context.type.text(TextSize.s15, weight: FontWeight.w700),
  ),
);
