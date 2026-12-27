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

import '../components/floating_notices.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/foreground_notification.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/redesign_theme.dart';

/// The payload key naming the feature a message comes from.
const _categoryKey = 'category';

/// The streak reminder, whose action is to play.
const _streakCategory = 'practice_streak';

/// The app-wide surface of a push received while the app is open (change:
/// surface-foreground-push). It is mounted above the navigator, so it covers any
/// screen; it renders the state and forwards the gestures, nothing else.
///
/// Drawings: `Refonte-notification-*`.
class ForegroundNotificationLayer extends ConsumerWidget {
  const ForegroundNotificationLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banner = ref.watch(
      foregroundNotificationProvider.select((s) => s.banner),
    );
    if (banner == null) return const SizedBox.shrink();
    final notifier = ref.read(foregroundNotificationProvider.notifier);
    final streak = banner.data[_categoryKey] == _streakCategory;
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            Gaps.lg,
            context.metrics.compact ? Gaps.sm : Gaps.xl,
            Gaps.lg,
            0,
          ),
          child: RedesignTheme(
            child: FloatingNotice(
              key: const Key('foreground-banner'),
              icon: streak ? Icons.local_fire_department : Icons.notifications,
              // The copy arrives already localized from the feature that owns
              // the category: it is shown as it is.
              title: banner.title,
              text: banner.body,
              actionLabel: streak
                  ? AppLocalizations.of(context).streakPlay
                  : null,
              onTap: notifier.tap,
              onClose: notifier.dismiss,
              closeKey: const Key('foreground-banner-dismiss'),
            ),
          ),
        ),
      ),
    );
  }
}
