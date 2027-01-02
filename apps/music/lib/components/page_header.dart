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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../layout/device_class.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'text_height.dart';

/// Top of a page opened over the areas: a cross, its title, and room for one
/// group of [actions] on the right.
///
/// Drawings: `Refonte-import-*`.
class ClosablePage extends StatelessWidget {
  const ClosablePage({
    super.key,
    required this.title,
    required this.closeTooltip,
    required this.onClose,
    required this.child,
    this.actions = const [],
  });

  final String title;
  final String closeTooltip;
  final VoidCallback onClose;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final side = compact ? 16.0 : 48.0;
    // The cross is drawn on the edge of the content, its touch area outside.
    final cross = side - (compact ? 12 : 14);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      // The fields stand above the keyboard already.
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: compact || bottomInset == 0
                ? (compact ? 14 : 32)
                : bottomInset + 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: cross,
                  right: side,
                  top: compact ? 4 : 20,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: compact ? 44 : 52),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: onClose,
                        tooltip: closeTooltip,
                        icon: Icon(Icons.close, size: compact ? 24 : 28),
                      ),
                      SizedBox(width: compact ? 8 : 18),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.title(
                            compact ? TitleSize.s21 : TitleSize.s34,
                          ),
                        ),
                      ),
                      for (final action in actions) ...[
                        const SizedBox(width: Gaps.md),
                        action,
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(height: compact ? 2 : 20),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A page in two parts: what is being looked at, then a narrow [form] with its
/// one [action] at the bottom. The form scrolls when it is short of room, the
/// action stays. Held upright, a small tablet has the form under the content.
///
/// Drawings: `Refonte-import-verifier-*`, `Refonte-partitions-debout-*`.
class ContentAndForm extends StatelessWidget {
  const ContentAndForm({
    super.key,
    required this.content,
    required this.form,
    required this.action,
  });

  final Widget content;
  final Widget form;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final upright = context.isUpright;
    final answers = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(top: compact || upright ? 0 : 6),
            child: form,
          ),
        ),
        const SizedBox(height: Gaps.sm),
        action,
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => upright
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 22,
              children: [
                SizedBox(
                  height: math.min(
                    heightForText(context, 366),
                    constraints.maxHeight * .45,
                  ),
                  child: content,
                ),
                Expanded(child: answers),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: compact ? 14 : 28,
              children: [
                Expanded(child: content),
                SizedBox(
                  width: (constraints.maxWidth * .47).clamp(
                    0,
                    compact ? 356 : 440,
                  ),
                  child: answers,
                ),
              ],
            ),
    );
  }
}
