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
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/catalog_search_notifier.dart';
import '../theme/cymbra_metrics.dart';

/// Leaves the import for the scores of the player.
class SeeMyScoresButton extends ConsumerWidget {
  const SeeMyScoresButton({super.key, required this.onLeave});

  /// Closes the import.
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ConstrainedBox(
    constraints: BoxConstraints(minWidth: context.metrics.compact ? 210 : 290),
    child: FilledButton.icon(
      onPressed: () {
        ref.read(catalogSearchProvider.notifier).setMyScoresOnly(true);
        onLeave();
      },
      icon: const Icon(Icons.library_music_outlined),
      label: Text(AppLocalizations.of(context).importSeeMine),
    ),
  );
}
