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

/// The way done towards the next level.
///
/// Drawings: `Refonte-profil-*`, `Refonte-points-*`, `Refonte-niveau-obtenu-*`.
class LevelBar extends StatelessWidget {
  const LevelBar({super.key, required this.value});

  /// From 0 to 1.
  final double value;

  @override
  Widget build(BuildContext context) {
    final height = context.metrics.compact ? 8.0 : 12.0;
    return LinearProgressIndicator(
      value: value,
      minHeight: height,
      borderRadius: BorderRadius.circular(height / 2),
    );
  }
}
