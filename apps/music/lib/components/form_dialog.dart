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

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';

/// A window that asks for something before it acts: a `MessageDialog` with
/// fields between its text and its buttons.
///
/// Drawings: `Refonte-profil-age-*`, `Refonte-supprimer-compte-mot-de-passe-*`.
class FormDialog extends StatelessWidget {
  const FormDialog({
    super.key,
    required this.title,
    required this.text,
    required this.content,
    required this.actions,
    this.error,
  });

  final String title;
  final String text;
  final Widget content;

  /// Why the last try failed.
  final String? error;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final metrics = context.metrics;
    final compact = metrics.compact;
    final size = compact ? TextSize.s15 : TextSize.s18;
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: metrics.dialogWidth),
        // The buttons stay in view when a keyboard takes the height.
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 20 : 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: metrics.dialogPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        style: context.type.title(
                          compact ? TitleSize.s24 : TitleSize.s34,
                        ),
                      ),
                      SizedBox(height: compact ? 5 : 10),
                      Text(
                        text,
                        style: context.type.muted(
                          size,
                          height: compact ? 1.4 : 1.5,
                        ),
                      ),
                      SizedBox(height: compact ? 15 : 25),
                      content,
                      if (error case final error?) ...[
                        const SizedBox(height: Gaps.sm),
                        ErrorLine(error),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(height: compact ? 18 : 44),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: metrics.dialogPadding,
                ),
                child: ButtonScale(
                  size: ButtonSize.large,
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: Gaps.md,
                    overflowSpacing: Gaps.sm,
                    children: actions,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Why something failed, read aloud when it appears.
class ErrorLine extends StatelessWidget {
  const ErrorLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: context.type.text(
        context.metrics.compact ? TextSize.s13 : TextSize.s15,
        weight: FontWeight.w600,
        color: Theme.of(context).colorScheme.error,
      ),
    ),
  );
}
