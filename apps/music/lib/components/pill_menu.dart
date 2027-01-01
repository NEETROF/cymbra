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
import 'chips.dart';

/// One line of a [PillMenu].
typedef PillMenuLine = ({
  Key? key,
  Widget? leading,
  String label,
  VoidCallback onTap,
});

/// A filter that is not set: pressing it opens its own answers just under it,
/// and pressing one of them chooses it and closes the list.
///
/// Drawings: `Refonte-catalogue-menu-*`.
class PillMenu extends StatefulWidget {
  const PillMenu({
    super.key,
    required this.label,
    required this.lines,
    this.action,
    this.pillKey,
    this.width = 236,
  });

  final String label;
  final List<PillMenuLine> lines;

  /// Under a line, for what is not an answer: managing the list itself.
  final PillMenuLine? action;
  final Key? pillKey;
  final double width;

  @override
  State<PillMenu> createState() => _PillMenuState();
}

class _PillMenuState extends State<PillMenu> {
  final _menu = MenuController();
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final action = widget.action;
    return MenuAnchor(
      controller: _menu,
      alignmentOffset: const Offset(0, Gaps.sm),
      onOpen: () => setState(() => _open = true),
      onClose: () {
        if (mounted) setState(() => _open = false);
      },
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(tokens.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(tokens.shadow),
        elevation: const WidgetStatePropertyAll(12),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(Gaps.sm)),
        minimumSize: WidgetStatePropertyAll(Size(widget.width, 0)),
        // A long name takes more of the screen before it is cut.
        maximumSize: WidgetStatePropertyAll(
          Size(widget.width * 1.5, MediaQuery.sizeOf(context).height * .62),
        ),
        side: WidgetStatePropertyAll(BorderSide(color: tokens.line)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      menuChildren: [
        for (final line in widget.lines)
          _line(context, line, height: 52, size: TextSize.s17),
        if (action != null) ...[
          if (widget.lines.isNotEmpty)
            const Divider(height: 9, thickness: 1, indent: 12, endIndent: 12),
          _line(
            context,
            action,
            height: 44,
            size: TextSize.s16,
            color: tokens.accent,
          ),
        ],
      ],
      builder: (context, menu, _) => FilterPill(
        key: widget.pillKey,
        label: widget.label,
        selected: false,
        tight: true,
        open: _open,
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }

  Widget _line(
    BuildContext context,
    PillMenuLine line, {
    required double height,
    required TextSize size,
    Color? color,
  }) => MenuItemButton(
    key: line.key,
    onPressed: line.onTap,
    leadingIcon: line.leading,
    style: ButtonStyle(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: WidgetStatePropertyAll(Size(widget.width - 16, height)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 14),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      foregroundColor: WidgetStatePropertyAll(color ?? context.tokens.text),
      iconColor: WidgetStatePropertyAll(color ?? context.tokens.mutedText),
      iconSize: const WidgetStatePropertyAll(20),
      textStyle: WidgetStatePropertyAll(
        context.type.text(
          size,
          weight: color == null ? FontWeight.w600 : FontWeight.w700,
        ),
      ),
    ),
    child: Text(line.label, maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}
