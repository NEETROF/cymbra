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

import '../components/buttons.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';

/// A part of a page that could not be read: it says so and offers to try again,
/// without taking the rest of the page down.
class SectionRetry extends StatelessWidget {
  const SectionRetry({super.key, required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Row(
    spacing: Gaps.md,
    children: [
      Expanded(child: Text(text, style: context.type.muted(TextSize.s15))),
      ButtonScale(
        size: ButtonSize.small,
        child: OutlinedButton(
          onPressed: onRetry,
          child: Text(AppLocalizations.of(context).curatorRetry),
        ),
      ),
    ],
  );
}
