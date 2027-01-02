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

import '../layout/device_class.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'piece_panel.dart';

/// A question of a [FilterPanel] and its possible answers.
typedef FilterGroup = ({String label, List<Widget> answers});

/// Every filter of a list: one column in the panel beside it, two over the
/// whole page of a phone.
///
/// Drawings: `Refonte-catalogue-filtres-*`, `Refonte-batterie-catalogue-filtres-*`.
class FilterPanel extends StatelessWidget {
  const FilterPanel({
    super.key,
    required this.title,
    required this.groups,
    required this.clear,
    required this.apply,
    required this.onClose,
    this.lead,
    this.leadAction,
  });

  final String title;

  /// Comes first, over the whole width: its answers are the player's own, so
  /// they stay on one line that scrolls.
  final FilterGroup? lead;

  /// At the end of the line of the [lead]'s name.
  final Widget? leadAction;
  final List<FilterGroup> groups;
  final Widget clear;
  final Widget apply;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final upright = context.isUpright;
    final margin = upright ? 24.0 : 20.0;
    return ColumnPanel(
      body: Padding(
        padding: EdgeInsets.fromLTRB(margin, compact ? 8 : 12, margin, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Heading(title, onClose: onClose),
            if (lead case final lead?)
              _Lead(lead, action: leadAction)
            else
              SizedBox(height: compact ? 2 : 8),
            if (compact)
              for (var i = 0; i < groups.length; i += 2)
                _Pair(groups[i], groups.elementAtOrNull(i + 1))
            else
              for (final group in groups) _Group(group),
          ],
        ),
      ),
      footer: Padding(
        padding: EdgeInsets.fromLTRB(
          margin,
          0,
          margin,
          context.byFormat(phone: 14, tablet: 28, desktop: 20),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: ButtonScale(
                size: ButtonSize.small,
                side: 16,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: compact || upright ? 140 : 124,
                  ),
                  child: clear,
                ),
              ),
            ),
            ButtonScale(
              size: compact || upright ? ButtonSize.large : ButtonSize.medium,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: compact ? 260 : (upright ? 270 : 200),
                ),
                child: apply,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: context.metrics.compact ? CymbraMetrics.touch : 48,
    // ignore: repeated_structure, a panel in the page has no route to close
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: context.type.title(
                context.metrics.compact
                    ? TitleSize.s22
                    : (context.isUpright ? TitleSize.s28 : TitleSize.s26),
              ),
            ),
          ),
        ),
        Transform.translate(
          offset: const Offset(10, 0),
          child: IconButton(
            icon: const Icon(Icons.close),
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onClose,
          ),
        ),
      ],
    ),
  );
}

/// Two groups side by side, or one and its empty half.
class _Pair extends StatelessWidget {
  const _Pair(this.first, this.second);

  final FilterGroup first;
  final FilterGroup? second;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 24,
    children: [
      Expanded(child: _Group(first)),
      Expanded(
        child: switch (second) {
          final second? => _Group(second),
          null => const SizedBox.shrink(),
        },
      ),
    ],
  );
}

/// The space under a group. A phone and a computer have less height.
EdgeInsets _under(BuildContext context) =>
    EdgeInsets.only(bottom: context.byFormat(phone: 8, tablet: 21, desktop: 7));

double _between(BuildContext context) => context.isUpright ? Gaps.sm : 6;

TextStyle _nameStyle(BuildContext context) => context.type.text(
  context.isUpright ? TextSize.s15 : TextSize.s14,
  weight: FontWeight.w600,
  color: context.tokens.mutedText,
);

class _Lead extends StatelessWidget {
  const _Lead(this.group, {this.action});

  final FilterGroup group;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: _under(context),
    child: Semantics(
      container: true,
      label: group.label,
      explicitChildNodes: true,
      // The action is taller than its line, and reaches over the answers.
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(top: context.metrics.compact ? 8 : 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                ExcludeSemantics(
                  child: Text(group.label, style: _nameStyle(context)),
                ),
                if (group.answers.isNotEmpty)
                  SizedBox(
                    width: double.infinity,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      // The panel cuts them at its edge, not at its margin.
                      clipBehavior: Clip.none,
                      child: Row(
                        spacing: _between(context),
                        children: group.answers,
                      ),
                    ),
                  )
                else
                  const SizedBox(width: double.infinity, height: 14),
              ],
            ),
          ),
          if (action case final action?)
            PositionedDirectional(
              top: context.metrics.compact ? -4 : -2,
              end: 0,
              // Its words end on the margin, not its padding.
              child: Transform.translate(
                offset: Offset(context.metrics.compact ? 16 : 24, 0),
                child: ButtonScale(size: ButtonSize.small, child: action),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Group extends StatelessWidget {
  const _Group(this.group);

  final FilterGroup group;

  @override
  Widget build(BuildContext context) => Padding(
    padding: _under(context),
    child: Semantics(
      container: true,
      label: group.label,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          ExcludeSemantics(
            child: Text(group.label, style: _nameStyle(context)),
          ),
          Wrap(
            spacing: _between(context),
            runSpacing: 6,
            children: group.answers,
          ),
        ],
      ),
    ),
  );
}

/// A page of the panel that finds one name in a list.
///
/// Drawings: `Refonte-catalogue-compositeur-*`.
class NamePanel extends StatelessWidget {
  const NamePanel({
    super.key,
    required this.title,
    required this.field,
    required this.onBack,
    required this.names,
    this.message,
  });

  final String title;
  final Widget field;
  final VoidCallback onBack;
  final List<NameLine> names;

  /// Said instead of the names when there is none.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final back = IconButton(
      icon: const Icon(Icons.arrow_back),
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onBack,
    );
    return ColumnPanel(
      body: Padding(
        padding: compact
            ? const EdgeInsets.fromLTRB(8, 8, 20, 8)
            : const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              Row(
                spacing: Gaps.md,
                children: [
                  back,
                  Expanded(child: field),
                ],
              )
            else ...[
              Row(
                spacing: Gaps.sm,
                children: [
                  Transform.translate(offset: const Offset(-8, 0), child: back),
                  Text(title, style: context.type.title(TitleSize.s26)),
                ],
              ),
              const SizedBox(height: Gaps.sm),
              field,
            ],
            const SizedBox(height: Gaps.sm),
            Padding(
              padding: EdgeInsets.only(left: compact ? 56 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (message case final message?)
                    Padding(
                      padding: const EdgeInsets.all(Gaps.lg),
                      child: Text(
                        message,
                        style: context.type.muted(TextSize.s15),
                      ),
                    ),
                  for (final (index, name) in names.indexed) ...[
                    if (index > 0) const Divider(),
                    name,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A name found, the letters typed in the accent colour.
class NameLine extends StatelessWidget {
  const NameLine({
    super.key,
    required this.name,
    required this.match,
    required this.onTap,
  });

  final String name;

  /// Which letters of [name] answer what was typed.
  final TextRange match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: context.metrics.compact ? 47 : 55,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gaps.lg),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                style: type.text(TextSize.s16),
                children: match.isValid && !match.isCollapsed
                    ? [
                        TextSpan(text: match.textBefore(name)),
                        TextSpan(
                          text: match.textInside(name),
                          style: type.text(
                            TextSize.s16,
                            weight: FontWeight.w700,
                            color: context.tokens.accent,
                          ),
                        ),
                        TextSpan(text: match.textAfter(name)),
                      ]
                    : [TextSpan(text: name)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
