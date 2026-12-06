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

/// Stands in for the app's file: the *Piano sound* setting. There is one piano
/// here, as in the prototype, so the field names it and offers nothing.
library;

import 'package:flutter/material.dart';

import '../state/piano_catalog.dart';
import '../theme/cymbra_theme.dart';

class SoundSelectorField extends StatelessWidget {
  const SoundSelectorField({
    super.key,
    required this.family,
    required this.value,
    required this.onChanged,
  });

  final SoundFamily family;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: CymbraColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Padding(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Text(
        'Upright Piano KW',
        style: TextStyle(color: CymbraColors.onSurfaceVariant),
      ),
    ),
  );
}
