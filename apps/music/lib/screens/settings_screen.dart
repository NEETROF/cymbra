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

import '../components/page_frame.dart';
import '../components/side_list.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/session_notifier.dart';
import '../state/session_state.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/redesign_theme.dart';
import 'settings/settings_groups.dart';
import 'settings/settings_listeners.dart';

/// Opens the settings of the app, from the menu or the profile. On a phone, which
/// shows one group at a time, [group] is the one shown first.
void openSettings(
  BuildContext context, {
  SettingsGroup group = SettingsGroup.appearance,
}) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(group: group)));

/// The settings of the app and of the account in one page (spec:
/// music-app-settings). A guest gets the look and the about groups only.
///
/// Drawings: `Refonte-reglages-app-*`.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.group = SettingsGroup.appearance});

  /// The group a phone shows first.
  final SettingsGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(sessionNotifierProvider) is SessionAuthenticated;
    return RedesignTheme(
      child: PageFrame(
        title: AppLocalizations.of(context).settingsTitle,
        child: SettingsSessionListener(
          child: signedIn
              ? AccountActionsListener(
                  child: _Settings(signedIn: true, group: group),
                )
              : _Settings(signedIn: false, group: group),
        ),
      ),
    );
  }
}

class _Settings extends StatelessWidget {
  const _Settings({required this.signedIn, required this.group});

  final bool signedIn;
  final SettingsGroup group;

  @override
  Widget build(BuildContext context) => context.metrics.compact
      ? _PhoneSettings(signedIn: signedIn, group: group)
      : _LargeSettings(signedIn: signedIn);
}

/// Two columns of cards, or one when the window is narrow.
class _LargeSettings extends StatelessWidget {
  const _LargeSettings({required this.signedIn});

  /// Below this width the texts of two columns would be cut.
  static const double _twoColumns = 760;

  final bool signedIn;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const look = AppearanceGroup();
      const about = AboutGroup();
      final wide = constraints.maxWidth >= _twoColumns;
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: Gaps.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 20,
          children: [
            if (!signedIn) const GuestInvitation(),
            if (!wide) ...[
              look,
              if (signedIn) ...const [AccountGroup(), PrivacyGroup()],
              about,
              if (signedIn) const DataDeletions(),
            ] else if (signedIn) ...[
              const _Pair(look, AccountGroup(), sameHeight: true),
              _Pair(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: context.byFormat(phone: 28, tablet: 28, desktop: 16),
                  children: const [PrivacyGroup(), DataDeletions()],
                ),
                about,
              ),
            ] else
              const _Pair(look, about),
          ],
        ),
      );
    },
  );
}

/// Two columns of the same width.
class _Pair extends StatelessWidget {
  const _Pair(this.left, this.right, {this.sameHeight = false});

  final Widget left;
  final Widget right;
  final bool sameHeight;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: sameHeight
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      spacing: 20,
      children: [
        Expanded(child: left),
        Expanded(child: right),
      ],
    );
    return sameHeight ? IntrinsicHeight(child: row) : row;
  }
}

/// The groups stay in a list on the left, the current one beside it.
class _PhoneSettings extends StatefulWidget {
  const _PhoneSettings({required this.signedIn, required this.group});

  final bool signedIn;
  final SettingsGroup group;

  @override
  State<_PhoneSettings> createState() => _PhoneSettingsState();
}

class _PhoneSettingsState extends State<_PhoneSettings> {
  late SettingsGroup _current = widget.group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final groups = [
      for (final group in SettingsGroup.values)
        if (widget.signedIn || group.forGuests) group,
    ];
    final current = groups.contains(_current) ? _current : groups.first;
    return SideListLayout(
      values: groups,
      selected: current,
      labelOf: (group) => group.label(l10n),
      iconOf: (group) => group.icon,
      onSelected: (group) => setState(() => _current = group),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          current.content,
          if (!widget.signedIn) ...const [
            SizedBox(height: 22),
            GuestInvitation(),
          ] else if (current == SettingsGroup.account) ...const [
            SizedBox(height: Gaps.xs),
            DataDeletions(),
          ],
        ],
      ),
    );
  }
}
