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

/// A long list on one card, and the text of the current line on another.
///
/// Drawings: `Refonte-licences-*`.
class ListDetail extends StatelessWidget {
  const ListDetail({
    super.key,
    required this.count,
    required this.selected,
    required this.nameOf,
    required this.valueOf,
    required this.onSelected,
    required this.title,
    required this.texts,
  });

  final int count;
  final int selected;
  final String Function(int index) nameOf;
  final String Function(int index) valueOf;
  final ValueChanged<int> onSelected;

  /// The text of the current line, in one or several parts.
  final String title;
  final List<({String? heading, String body})> texts;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 14 : 32),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: compact ? 12 : 20,
          children: [
            SizedBox(
              // Never more than half, in a narrow window.
              width: (compact ? 280.0 : 420.0).clamp(
                0,
                constraints.maxWidth / 2,
              ),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: count,
                  itemBuilder: (context, index) => _Line(
                    name: nameOf(index),
                    value: valueOf(index),
                    current: index == selected,
                    first: index == 0,
                    onTap: () => onSelected(index),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: _Detail(
                  key: ValueKey(selected),
                  title: title,
                  texts: texts,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.name,
    required this.value,
    required this.current,
    required this.first,
    required this.onTap,
  });

  final String name;
  final String value;
  final bool current;
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: current,
        // Over the row, so that it keeps its height.
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: first ? null : Border(top: BorderSide(color: tokens.line)),
          ),
          child: Ink(
            color: current ? tokens.accentSoft : null,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: compact ? 48 : 64),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 24),
                  child: Row(
                    spacing: Gaps.sm,
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.text(
                            compact ? TextSize.s14 : TextSize.s17,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        value,
                        style: context.type.muted(
                          compact ? TextSize.s12 : TextSize.s15,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({super.key, required this.title, required this.texts});

  final String title;
  final List<({String? heading, String body})> texts;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return SelectionArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          compact ? 16 : 30,
          compact ? 12 : 24,
          compact ? 16 : 30,
          Gaps.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: context.type.title(
                  compact ? TitleSize.s20 : TitleSize.s28,
                ),
              ),
            ),
            for (final (:heading, :body) in texts) ...[
              SizedBox(height: compact ? 1 : 5),
              if (heading case final heading?)
                Text(
                  heading,
                  style: context.type.text(
                    compact ? TextSize.s13 : TextSize.s17,
                    weight: FontWeight.w600,
                    color: context.tokens.accent,
                  ),
                ),
              SizedBox(height: compact ? 11 : 16),
              Text(
                body,
                style: context.type.muted(
                  compact ? TextSize.s14 : TextSize.s17,
                ),
              ),
              const SizedBox(height: Gaps.xxl),
            ],
          ],
        ),
      ),
    );
  }
}
