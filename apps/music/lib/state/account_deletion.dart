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

import 'dart:convert';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/account_service.dart';
import '../services/auth_service.dart';
import '../services/grpc_client.dart';
import '../services/oidc_token_source.dart';
import 'account_deletion_state.dart';
import 'connected_accounts_state.dart';
import 'session_notifier.dart';

part 'account_deletion.g.dart';

/// The sign-in method the player proves their identity with before the account
/// is deleted: the password when the account has one, since it needs nothing
/// else; otherwise a linked provider this platform can open. Null when none can
/// be used here.
LinkedIdentity? deletionIdentity(
  ConnectedAccountsState accounts,
  OidcTokenSource oidc,
) {
  LinkedIdentity? find(String provider) =>
      accounts.items.where((i) => i.provider == provider).firstOrNull;
  return find(LinkedIdentity.providerLocal) ??
      (oidc.googleAvailable ? find(LinkedIdentity.providerGoogle) : null) ??
      (oidc.appleAvailable ? find(LinkedIdentity.providerApple) : null);
}

/// The account a provider's `id_token` stands for (its `sub`), or null when the
/// token cannot be read. The signature is the server's business.
String? idTokenSubject(String idToken) {
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(idToken.split('.')[1]))),
    );
    return (payload as Map<String, dynamic>)['sub'] as String?;
  } catch (_) {
    return null;
  }
}

/// Deletes the account once the player proved who they are (spec: "Account
/// deletion": both gates remain). The confirmation comes first, in the dialog
/// that calls this.
///
/// The proof has to be about THIS account. The provider's window lets the
/// player pick another one; what they confirmed is the account they are signed
/// in to, so any other one is refused before the server hears of it. The proof
/// is never adopted as the session either.
@riverpod
class AccountDeletion extends _$AccountDeletion {
  static const _refused = AuthException(AuthError.unauthenticated);

  AuthService get _auth => ref.read(authServiceProvider);

  @override
  AccountDeletionState build() => const AccountDeletionState.idle();

  /// [identity] is what [deletionIdentity] gave; [password] goes with a local
  /// one.
  Future<void> delete(LinkedIdentity? identity, {String password = ''}) async {
    if (state is AccountDeletionRunning) return;
    state = const AccountDeletionState.running();
    AuthTokens? proof;
    try {
      if (identity == null) throw _refused;
      proof = await _prove(identity, password);
      if (proof == null) {
        state = const AccountDeletionState.idle();
        return;
      }
      // On success the session ends, and the listener of the settings page
      // closes everything above the first page.
      await ref.read(sessionNotifierProvider.notifier).deleteAccount();
    } on AuthException catch (e) {
      await _fail(e, proof);
    } catch (_) {
      // The browser or the native window failed: not an AuthException.
      await _fail(const AuthException(AuthError.unknown), proof);
    }
  }

  /// Null when the player closed the provider's window.
  Future<AuthTokens?> _prove(LinkedIdentity identity, String password) async {
    if (identity.provider == LinkedIdentity.providerLocal) {
      // The subject of a local identity is its address.
      return _auth.signInLocal(email: identity.subject, password: password);
    }
    final oidc = ref.read(oidcTokenSourceProvider);
    final idToken = identity.provider == LinkedIdentity.providerGoogle
        // A real check, not the account the phone remembers.
        ? await oidc.googleIdToken(forceChooser: true)
        : await oidc.appleIdToken();
    if (idToken == null) return null;
    if (idTokenSubject(idToken) != identity.subject) throw _refused;
    return _auth.signInOidc(idToken);
  }

  Future<void> _fail(AuthException cause, AuthTokens? proof) async {
    state = AccountDeletionState.failed(cause);
    if (proof == null) return;
    try {
      // The session opened for the check has no use any more.
      await _auth.logout(proof.refreshToken);
    } catch (_) {
      // Best effort: it expires on its own.
    }
  }
}
