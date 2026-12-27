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

import '../components/message_dialog.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/notification_prefs.dart';
import '../state/push_categories.dart';
import '../state/usage_consent.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'desktop_update_tile.dart';

/// The choices that sat on the former profile page: statistics, notifications,
/// and the update of the desktop app.
///
/// Transitional (change: restyle-music-app): the page of the app settings takes
/// them over, and the gear of the profile opens that page then.
Future<void> showProfilePreferences(BuildContext context) =>
    showCymbraDialog<void>(context, builder: (_) => const _Preferences());

class _Preferences extends StatelessWidget {
  const _Preferences();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final metrics = context.metrics;
    return Dialog(
      key: const Key('profile-preferences'),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: metrics.dialogWidth),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(metrics.dialogPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Gaps.sm,
            children: [
              Text(
                l10n.settings,
                style: context.type.title(
                  metrics.compact ? TitleSize.s24 : TitleSize.s34,
                ),
              ),
              const _UsageConsentToggle(),
              const _NotificationCategoryToggles(),
              const DesktopUpdateTile(),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const Key('profile-preferences-close'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: Text(l10n.streakSheetClose),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Self-only usage-analytics consent (change: add-feature-usage-analytics),
/// grouped here with the visibility control since both are profile-level
/// privacy settings (moved off the account menu).
class _UsageConsentToggle extends ConsumerWidget {
  const _UsageConsentToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final enabled = ref.watch(usageConsentProvider);
    return SwitchListTile.adaptive(
      key: const Key('profile-usage-consent'),
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.usageAnalyticsSetting),
      value: enabled,
      onChanged: (value) => ref.read(usageConsentProvider.notifier).set(value),
    );
  }
}

/// One switch per declared notification category (change: add-push-notifications),
/// sitting with the other self-only profile preferences.
///
/// The list is **empty** until a feature declares its notification type, so this
/// renders nothing today — adding a category is the only change needed to grow a
/// switch here. The UI calls the notifier, never the registry service.
class _NotificationCategoryToggles extends ConsumerWidget {
  const _NotificationCategoryToggles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final categories = ref.watch(pushCategoriesProvider);
    if (categories.isEmpty) return const SizedBox.shrink();
    // Watched (not read) so a flipped switch re-renders.
    ref.watch(notificationPrefsProvider);
    final prefs = ref.read(notificationPrefsProvider.notifier);
    return Column(
      children: [
        for (final category in categories)
          SwitchListTile.adaptive(
            key: Key('profile-notification-${category.id}'),
            contentPadding: EdgeInsets.zero,
            title: Text(category.label(l10n)),
            value: prefs.isEnabled(category),
            onChanged: (value) => prefs.setEnabled(category, value),
          ),
      ],
    );
  }
}
