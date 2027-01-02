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

/// Something one can do from an [ActionMenuButton].
typedef MenuAction = ({IconData icon, String label, VoidCallback onSelected});

/// The round button with an arrow, and the few actions it opens.
///
/// Drawings: `Refonte-sons-*` ("Autres actions pour…"), closed. The open menu
/// is not drawn: it takes the look of the other panels.
class ActionMenuButton extends StatelessWidget {
  const ActionMenuButton({
    super.key,
    required this.label,
    required this.actions,
    this.filled = true,
  });

  /// Says what the actions are about, for a screen reader.
  final String label;
  final List<MenuAction> actions;

  /// Whether the button has a background of its own.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(tokens.raised),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(12),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(Gaps.sm)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 16 : 20),
          ),
        ),
      ),
      menuChildren: [
        for (final action in actions)
          MenuItemButton(
            leadingIcon: Icon(action.icon, size: 22, color: tokens.mutedText),
            style: ButtonStyle(
              minimumSize: WidgetStatePropertyAll(
                Size(CymbraMetrics.touch, compact ? 46 : 54),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Gaps.md),
                ),
              ),
              foregroundColor: WidgetStatePropertyAll(tokens.text),
              textStyle: WidgetStatePropertyAll(
                context.type.text(
                  compact ? TextSize.s14 : TextSize.s16,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            onPressed: action.onSelected,
            child: Text(action.label),
          ),
      ],
      builder: (context, menu, _) => IconButton(
        tooltip: label,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(CymbraMetrics.touch),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: filled ? tokens.raised : null,
        ),
        icon: const Icon(Icons.expand_more_rounded, size: 22),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}
