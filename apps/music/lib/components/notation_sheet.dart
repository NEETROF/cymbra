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
import '../theme/cymbra_tokens.dart';

/// The sheet the notation is drawn on while playing: paper, or the dark
/// surface the player chose for the notation, whatever the theme of the app.
/// Its subtree takes the colours that read on it.
///
/// Drawings: `Refonte-lecteur-portee-*`, `Refonte-lecteur-partition-*`.
class NotationSheet extends StatelessWidget {
  const NotationSheet({super.key, required this.dark, required this.child});

  final bool dark;
  final Widget child;

  // The player rebuilds at every frame: the theme is built once.
  static final _themes = <(CymbraTokens, bool, CymbraMetrics), ThemeData>{};

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final metrics = context.metrics;
    final sheet = dark ? CymbraTokens.dark : tokens.onPaper;
    return Theme(
      data: _themes[(tokens, dark, metrics)] ??= buildAppTheme(sheet, metrics),
      child: Material(
        color: dark ? sheet.surface : sheet.paper,
        borderRadius: BorderRadius.circular(metrics.paper),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}
