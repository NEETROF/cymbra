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
import 'buttons.dart';

/// At the end of a title: leads to the whole of what is under it.
///
/// Drawings: `Refonte-places-*` ("Tous"), `Refonte-profil-*`.
class SeeAllLink extends StatelessWidget {
  const SeeAllLink({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Transform.translate(
    // Its text ends with the page, not its touch area.
    offset: const Offset(Gaps.lg, 0),
    child: ButtonScale(
      size: ButtonSize.small,
      child: TextButton.icon(
        iconAlignment: IconAlignment.end,
        icon: const Icon(Icons.chevron_right, size: 18),
        label: Text(label),
        onPressed: onPressed,
      ),
    ),
  );
}
