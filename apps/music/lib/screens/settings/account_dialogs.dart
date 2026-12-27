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
import 'package:intl/intl.dart' show DateFormat;

import '../../components/buttons.dart';
import '../../components/form_dialog.dart';
import '../../components/labelled_field.dart';
import '../../components/message_dialog.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/music_data_erasure.dart';
import '../../state/now_provider.dart';
import '../../state/session_notifier.dart';
import '../../state/sign_out_everywhere.dart';
import '../auth/forgot_password_screen.dart';

/// Asks before an action that can be undone. True only when confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String text,
  required String confirm,
}) async =>
    await showCymbraDialog<bool>(
      context,
      builder: (context) => MessageDialog(
        title: title,
        text: text,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            key: const Key('confirm-action'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirm),
          ),
        ],
      ),
    ) ??
    false;

/// Erases the player's Music data once confirmed. The outcome comes back as
/// state: see `AccountActionsListener`.
///
/// Drawings: `Refonte-effacer-donnees-*`.
Future<void> showEraseMusicDataDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showCymbraDialog<bool>(
    context,
    builder: (context) => MessageDialog(
      title: l10n.eraseMusicDataTitle,
      text: l10n.eraseMusicDataBody,
      actions: [
        OutlinedButton(
          key: const Key('erase-keep'),
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.eraseMusicDataKeep),
        ),
        DangerButton(
          key: const Key('erase-confirm'),
          label: l10n.eraseMusicDataConfirm,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await ref.read(musicDataErasureProvider.notifier).erase();
}

/// Drawings: `Refonte-deconnexion-partout-*`.
Future<void> showSignOutEverywhereDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await confirmAction(
    context,
    title: l10n.signOutEverywhereTitle,
    text: l10n.signOutEverywhereBody,
    confirm: l10n.signOutEverywhereConfirm,
  );
  if (!confirmed || !context.mounted) return;
  await ref.read(signOutEverywhereProvider.notifier).run();
}

/// Changes the password of the account through the pages of a forgotten one.
///
/// The server then ends every session, so the player is told first, and the
/// session kept on this device ends with the others.
Future<void> changePassword(
  BuildContext context,
  WidgetRef ref, {
  required String email,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await confirmAction(
    context,
    title: l10n.changePasswordTitle,
    text: l10n.changePasswordBody,
    confirm: l10n.actionContinue,
  );
  if (!confirmed || !context.mounted) return;
  // Any answer means it was changed: the page may answer with the e-mail.
  // Without the rail, as drawn.
  final changed = await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<Object>(
      builder: (_) => ForgotPasswordScreen(initialEmail: email),
    ),
  );
  if (changed == null || !context.mounted) return;
  await ref.read(sessionNotifierProvider.notifier).signOut();
}

/// Asks for the date of birth. Null when the player gives up.
///
/// Drawings: `Refonte-profil-age-*`.
Future<DateTime?> askBirthDate(BuildContext context) =>
    showCymbraDialog<DateTime>(
      context,
      builder: (_) => const BirthDateDialog(),
    );

/// Three lists rather than a calendar: a birth year is far away, and no
/// keyboard has to open. Nothing is picked at first, so that a careless
/// confirmation cannot send a date.
class BirthDateDialog extends ConsumerStatefulWidget {
  const BirthDateDialog({super.key});

  @override
  ConsumerState<BirthDateDialog> createState() => _BirthDateDialogState();
}

class _BirthDateDialogState extends ConsumerState<BirthDateDialog> {
  static const _firstYear = 1900;

  late final DateTime _today = ref.read(nowFnProvider)();
  int? _day;
  int? _month;
  int? _year;

  /// Days of the month picked. Before a year is, February has 29.
  int get _days => switch (_month) {
    final month? => DateUtils.getDaysInMonth(_year ?? 2000, month),
    null => 31,
  };

  /// The date picked, once it is whole and not in the future.
  DateTime? get _date {
    if ((_day, _month, _year) case (final day?, final month?, final year?)) {
      final date = DateTime(year, month, day);
      return date.isAfter(_today) ? null : date;
    }
    return null;
  }

  void _change(VoidCallback change) => setState(() {
    change();
    // The 31st does not exist in every month.
    if ((_day ?? 0) > _days) _day = null;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The name of the month alone, as the lists of the other apps give it.
    final months = DateFormat.LLLL(l10n.localeName);
    final date = _date;
    return FormDialog(
      title: l10n.birthDateTitle,
      text: l10n.birthDateBody,
      content: Row(
        spacing: 12,
        children: [
          Expanded(
            child: PickerField<int>(
              key: const Key('birth-day'),
              label: l10n.birthDateDay,
              values: [for (var day = 1; day <= _days; day++) day],
              selected: _day,
              labelOf: (day) => '$day',
              onSelected: (day) => _change(() => _day = day),
            ),
          ),
          Expanded(
            child: PickerField<int>(
              key: const Key('birth-month'),
              label: l10n.birthDateMonth,
              values: [for (var month = 1; month <= 12; month++) month],
              selected: _month,
              labelOf: (month) => months.format(DateTime(2000, month)),
              onSelected: (month) => _change(() => _month = month),
            ),
          ),
          Expanded(
            child: PickerField<int>(
              key: const Key('birth-year'),
              label: l10n.birthDateYear,
              values: [
                for (var year = _today.year; year >= _firstYear; year--) year,
              ],
              selected: _year,
              // An adult's year, far from the limit it is checked against.
              startAt: _today.year - 25,
              labelOf: (year) => '$year',
              onSelected: (year) => _change(() => _year = year),
            ),
          ),
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('birth-continue'),
          onPressed: date == null ? null : () => Navigator.pop(context, date),
          child: Text(l10n.actionContinue),
        ),
      ],
    );
  }
}
