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

/// A window where one picks one of a few choices, which closes it.
///
/// Drawings: `Refonte-seance-objectif-*`.
class PickWindow extends StatelessWidget {
  const PickWindow({
    super.key,
    required this.title,
    this.text,
    required this.choices,
    this.large = false,
  });

  final String title;
  final String? text;

  /// `PickRow`s, or `OpenRow`s.
  final List<Widget> choices;

  /// Whether the choices are few and big.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final margin = context.metrics.dialogPadding;
    final (width, under, between) = switch ((large, compact)) {
      (true, true) => (580.0, 18.0, 8.0),
      (true, false) => (760.0, 31.0, 14.0),
      (false, true) => (560.0, 18.0, 6.0),
      (false, false) => (620.0, 24.0, 10.0),
    };
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                margin,
                compact ? 20 : 35,
                margin,
                large ? margin : 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 40),
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: context.type.title(
                          compact ? TitleSize.s25 : TitleSize.s36,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  if (text case final text?) ...[
                    SizedBox(height: compact ? 5 : 8),
                    Text(
                      text,
                      style: context.type.muted(
                        compact ? TextSize.s14 : TextSize.s18,
                      ),
                    ),
                  ],
                  SizedBox(height: under),
                  Column(spacing: between, children: choices),
                ],
              ),
            ),
            Positioned(
              top: compact ? 6 : 20,
              right: compact ? 6 : 18,
              child: IconButton(
                icon: Icon(Icons.close, color: context.tokens.mutedText),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A choice of a [PickWindow], and what it is for.
class PickRow extends StatelessWidget {
  const PickRow({
    super.key,
    required this.title,
    required this.text,
    required this.selected,
    required this.onPressed,
  });

  final String title;
  final String text;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 14 : 18),
      side: selected
          ? BorderSide(color: tokens.accent, width: 2)
          : BorderSide.none,
    );
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: Material(
          color: selected ? tokens.accentSoft : tokens.raised,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onPressed,
            child: Container(
              constraints: BoxConstraints(minHeight: compact ? 62 : 86),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 18 : 24,
                vertical: Gaps.sm,
              ),
              // ignore: repeated_structure, a choice is not a line of a ranking
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: compact ? 1 : 3,
                      children: [
                        Text(
                          title,
                          style: context.type.title(
                            compact ? TitleSize.s16 : TitleSize.s20,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          text,
                          style: context.type.muted(
                            compact ? TextSize.s13 : TextSize.s16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Icon(
                      Icons.check_circle,
                      size: compact ? 24 : 28,
                      color: tokens.accent,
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

/// A choice that leads somewhere, with a picture of what it is.
///
/// Drawings: `Refonte-test-question-*`.
class OpenRow extends StatelessWidget {
  const OpenRow({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 16 : 22),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: tokens.raised,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onPressed,
            child: Container(
              constraints: BoxConstraints(minHeight: compact ? 84 : 124),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 16 : 24,
                vertical: Gaps.sm,
              ),
              child: Row(
                spacing: compact ? 16 : 24,
                children: [
                  CircleAvatar(
                    radius: compact ? 24 : 34,
                    backgroundColor: tokens.accentSoft,
                    child: Icon(
                      icon,
                      size: compact ? 26 : 36,
                      color: tokens.accent,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: compact ? 5 : 7,
                      children: [
                        Text(
                          title,
                          style: context.type.title(
                            compact ? TitleSize.s18 : TitleSize.s25,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          text,
                          style: context.type.muted(
                            compact ? TextSize.s13 : TextSize.s16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: compact ? 22 : 28,
                    color: tokens.mutedText,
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
