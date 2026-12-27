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
import '../state/coaching_notifier.dart';
import '../theme/cymbra_theme.dart';
import 'coach_copy.dart';

/// A one-time hint rendered **inline**, next to the feature it introduces, for
/// surfaces where a veil would be heavy-handed (a section of a scrollable
/// screen): it sits in the flow, never blocks the action, and disappears for
/// good once dismissed.
class CoachHintCallout extends ConsumerWidget {
  const CoachHintCallout({
    required this.hint,
    this.icon = Icons.lightbulb_outline,
    super.key,
  });

  final CoachHint hint;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coaching = ref.watch(coachingProvider);
    if (!coaching.shouldShow(hint)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final copy = coachHintCopy(l10n, hint);
    return Padding(
      key: Key('coach-hint-${hint.name}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
          decoration: BoxDecoration(
            color: CymbraColors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: CymbraColors.tertiary.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: CymbraColors.tertiary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy.title,
                      style: const TextStyle(
                        color: CymbraColors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      copy.body,
                      style: const TextStyle(
                        color: CymbraColors.onSurfaceVariant,
                        fontSize: 13.5,
                        height: 1.3,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: Key('coach-hint-dismiss-${hint.name}'),
                        onPressed: () =>
                            ref.read(coachingProvider.notifier).markSeen(hint),
                        child: Text(l10n.coachGotIt),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
