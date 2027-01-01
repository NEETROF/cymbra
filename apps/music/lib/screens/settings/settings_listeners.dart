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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../services/auth_service.dart' show AuthError, AuthException;
import '../../state/music_data_erasure.dart';
import '../../state/profile_notifier.dart';
import '../../state/session_notifier.dart';
import '../../state/session_state.dart';
import '../../state/sign_out.dart';
import '../../state/sign_out_everywhere.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/done_pill.dart';
import 'account_dialogs.dart';
import 'sign_out_dialog.dart';

/// Closes the settings, and whatever is open above them, once the session has
/// ended: signed out, signed out everywhere, password changed or account
/// deleted.
class SettingsSessionListener extends ConsumerWidget {
  const SettingsSessionListener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(sessionNotifierProvider, (_, next) {
      if (next is! SessionUnauthenticated) return;
      // The dialogs and the pages without the rail are on the root navigator.
      Navigator.of(context).popUntil((route) => route.isFirst);
      Navigator.of(
        context,
        rootNavigator: true,
      ).popUntil((route) => route.isFirst);
    });
    return child;
  }
}

/// What follows the actions of the settings: the profile read again, the date
/// of birth asked for, or a failure told. The profile page uses it too.
class AccountActionsListener extends ConsumerStatefulWidget {
  const AccountActionsListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AccountActionsListener> createState() =>
      _AccountActionsListenerState();
}

class _AccountActionsListenerState
    extends ConsumerState<AccountActionsListener> {
  /// Whether the request under way carries a date of birth.
  bool _dateSent = false;

  /// The settings open over the profile: only the page on screen answers.
  bool get _onScreen => ModalRoute.of(context)?.isCurrent ?? true;

  @override
  Widget build(BuildContext context) {
    ref.listen(profileVisibilityControllerProvider, (_, next) {
      if (next.isLoading || !_onScreen) return;
      final dateSent = _dateSent;
      _dateSent = false;
      next.whenOrNull(
        data: (visibility) {
          final userId = ref.read(currentUserIdProvider);
          if (visibility == null || userId == null) return;
          ref.invalidate(playerProfileProvider(userId));
        },
        error: (error, _) => _onVisibilityRefused(error, dateSent: dateSent),
      );
    });
    ref.listen(signOutEverywhereProvider, (_, next) {
      if (next is AsyncError && _onScreen) {
        _tell((l10n) => l10n.signOutEverywhereError);
      }
    });
    ref.listen(signOutProvider, (previous, next) {
      if (!next.asks || (previous?.asks ?? false) || !_onScreen) return;
      unawaited(
        showSignOutDialog(context).whenComplete(
          // Closed in any way, unless signing out closed it.
          ref.read(signOutProvider.notifier).cancel,
        ),
      );
    });
    ref.listen(musicDataErasureProvider, (_, next) {
      if (!_onScreen) return;
      if (next == MusicErasure.done) {
        showDonePill(context, AppLocalizations.of(context).eraseMusicDataDone);
      } else if (next == MusicErasure.failed) {
        _tell((l10n) => l10n.eraseMusicDataFailed);
      }
    });
    return widget.child;
  }

  /// The server refuses a public profile until it knows the player is old
  /// enough. Only it knows whether it does, so the date is asked for when it
  /// says so, not at every change.
  Future<void> _onVisibilityRefused(
    Object error, {
    required bool dateSent,
  }) async {
    final aboutAge =
        error is AuthException && error.error == AuthError.failedPrecondition;
    if (!aboutAge) return _tell((l10n) => l10n.profileVisibilityError);
    if (dateSent) return _tell((l10n) => l10n.profileTooYoung);
    final date = await askBirthDate(context);
    if (date == null || !mounted) return;
    _dateSent = true;
    await ref
        .read(profileVisibilityControllerProvider.notifier)
        .setVisibility('public', dateOfBirth: date);
  }

  void _tell(String Function(AppLocalizations l10n) message) => showAppSnackBar(
    ScaffoldMessenger.of(context),
    message(AppLocalizations.of(context)),
  );
}
