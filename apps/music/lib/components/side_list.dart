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

/// On a phone, a list of groups that stays visible with the content of the
/// current one beside it.
///
/// Drawings: `Refonte-reglages-app-*-mobile`, `Refonte-credits-*-mobile`.
class SideListLayout<T> extends StatelessWidget {
  const SideListLayout({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    required this.child,
    this.iconOf,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final IconData Function(T value)? iconOf;
  final ValueChanged<T> onSelected;

  /// The content of the current group. It scrolls on its own.
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 212,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: Gaps.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              for (final value in values)
                _SideEntry(
                  label: labelOf(value),
                  icon: iconOf?.call(value),
                  current: value == selected,
                  onTap: () => onSelected(value),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: SingleChildScrollView(
          key: ValueKey(selected),
          padding: const EdgeInsets.only(bottom: Gaps.lg),
          child: child,
        ),
      ),
    ],
  );
}

class _SideEntry extends StatelessWidget {
  const _SideEntry({
    required this.label,
    required this.icon,
    required this.current,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      button: true,
      selected: current,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: current ? tokens.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(CymbraMetrics.entry),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          // ignore: repeated_structure, a choice whose label may wrap, not a one-line place of the rail
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                spacing: Gaps.md,
                children: [
                  if (icon case final icon?)
                    Icon(
                      icon,
                      size: 22,
                      color: current ? tokens.accent : tokens.mutedText,
                    ),
                  Expanded(
                    child: Text(
                      label,
                      style: context.type.text(
                        TextSize.s15,
                        weight: current ? FontWeight.w700 : FontWeight.w600,
                        color: current ? tokens.accent : tokens.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
