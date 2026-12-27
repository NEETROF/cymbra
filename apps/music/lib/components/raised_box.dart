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

/// A block set apart inside a card or a dialog.
///
/// Drawings: `Refonte-serie-a-reprendre-*`.
class RaisedBox extends StatelessWidget {
  const RaisedBox({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.tokens.raised,
        borderRadius: BorderRadius.circular(compact ? 14 : 18),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 16 : 24,
          vertical: compact ? 10 : 18,
        ),
        child: child,
      ),
    );
  }
}
