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

import '../../components/buttons.dart';
import '../../components/provider_button.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../services/auth_service.dart';
import '../../services/oidc_token_source.dart';
import '../../state/auth_flow.dart';
import '../../theme/app_theme.dart';
import '../../theme/cymbra_metrics.dart';
import '../../theme/cymbra_type.dart';
import '../../theme/redesign_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/legal_link.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';
import 'email_sign_in_screen.dart';

/// The ways to open an account, beside an ivory panel, with a way out that needs
/// none. The entry of the app and the invitations differ only by their words,
/// their panel and what the way out does.
///
/// Drawings: `Refonte-connexion-texte-*`, `Refonte-invitation-*`.
class AuthChoicePage extends ConsumerStatefulWidget {
  const AuthChoicePage({
    super.key,
    required this.keyPrefix,
    required this.panel,
    required this.corner,
    required this.title,
    required this.text,
    required this.wayOut,
    required this.onWayOut,
    this.note,
    this.largeTitle = false,
  });

  /// Tells the buttons of each surface apart in tests (`entry-google`,
  /// `invite-google`).
  final String keyPrefix;
  final Widget panel;

  /// What is at the top right: the language, or the cross.
  final Widget corner;
  final String title;
  final String text;

  /// The button that goes on without an account.
  final String wayOut;
  final Future<void> Function() onWayOut;

  /// What the way out means; there is no room for it on a phone.
  final String? note;

  /// A phone title one step larger, as on the invitation.
  final bool largeTitle;

  @override
  ConsumerState<AuthChoicePage> createState() => _AuthChoicePageState();
}

class _AuthChoicePageState extends ConsumerState<AuthChoicePage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on AuthException catch (e) {
      // The user only ever sees the localized copy, so log the cause: an
      // `unknown` maps to the same generic sentence as a platform failure, and
      // without this the two are indistinguishable in a release build.
      debugPrint('${widget.keyPrefix}: auth failure: $e');
      if (mounted) showAuthError(context, e);
    } catch (e) {
      // A native SDK / platform failure must not crash the page, but it must be
      // traceable (release builds only surface the generic message).
      debugPrint('${widget.keyPrefix}: platform failure: $e');
      if (mounted) showAppSnackBar(messenger, l10n.entryError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  VoidCallback? _action(Future<void> Function() action) =>
      _busy ? null : () => _run(action);

  @override
  Widget build(BuildContext context) => RedesignTheme(
    child: Stack(
      children: [
        AuthPanelLayout(
          panel: widget.panel,
          child: Builder(
            builder: (context) =>
                context.metrics.compact ? _phone(context) : _large(context),
          ),
        ),
        if (_busy)
          const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(minHeight: 3),
          ),
      ],
    ),
  );

  Widget _phone(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 54,
        child: Transform.translate(
          offset: const Offset(10, 0),
          child: Align(alignment: Alignment.bottomRight, child: widget.corner),
        ),
      ),
      Expanded(
        child: _ScrollWithFoot(
          bottom: 28,
          foot: const LegalConsent(),
          children: [
            Text(
              widget.title,
              style: context.type.title(
                widget.largeTitle ? TitleSize.s23 : TitleSize.s21,
              ),
            ),
            const SizedBox(height: 3),
            Text(widget.text, style: context.type.muted(TextSize.s14)),
            const SizedBox(height: Gaps.md),
            ..._providers(context, gap: 8),
            const SizedBox(height: 6),
            _wayOut(),
          ],
        ),
      ),
    ],
  );

  Widget _large(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final tall = constraints.maxHeight > 960;
      // The title may run past the column rather than break.
      final past = ((constraints.maxWidth - 440) / 2).clamp(0.0, 100.0);
      Widget column(List<Widget> children) => Padding(
        padding: EdgeInsets.only(right: past),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
      return Center(
        child: Container(
          width: 440 + 2 * past,
          padding: EdgeInsets.only(left: past),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                top: 100,
                child: _ScrollWithFoot(
                  bottom: tall ? 58 : 46,
                  foot: column(const [LegalConsent()]),
                  children: [
                    SizedBox(
                      height: (constraints.maxHeight * .409 - 264).clamp(
                        0,
                        200,
                      ),
                    ),
                    Text(
                      widget.title,
                      style: context.type.title(TitleSize.s34),
                    ),
                    const SizedBox(height: Gaps.sm),
                    column([
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Text(
                          widget.text,
                          style: context.type.muted(
                            TextSize.s18,
                            height: 26 / 18,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      ..._providers(context, gap: 14),
                      const SizedBox(height: 22),
                      _wayOut(),
                      if (widget.note case final note?)
                        Text(
                          note,
                          textAlign: TextAlign.center,
                          style: context.type.muted(TextSize.s15),
                        ),
                    ]),
                  ],
                ),
              ),
              Positioned(
                top: tall ? 48 : 28,
                right: past - 8,
                child: widget.corner,
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _wayOut() => ButtonScale(
    size: ButtonSize.large,
    child: TextButton(
      key: Key('${widget.keyPrefix}-guest'),
      onPressed: _action(widget.onWayOut),
      child: Text(widget.wayOut),
    ),
  );

  List<Widget> _providers(BuildContext context, {required double gap}) {
    final l10n = AppLocalizations.of(context);
    final oidc = ref.watch(oidcTokenSourceProvider);
    final flow = ref.read(authFlowProvider);
    return [
      if (oidc.googleAvailable) ...[
        ProviderButton(
          key: Key('${widget.keyPrefix}-google'),
          provider: SignInProvider.google,
          label: l10n.entryContinueGoogle,
          onPressed: _action(flow.signInWithGoogle),
        ),
        SizedBox(height: gap),
      ],
      if (oidc.appleAvailable) ...[
        ProviderButton(
          key: Key('${widget.keyPrefix}-apple'),
          provider: SignInProvider.apple,
          label: l10n.entryContinueApple,
          onPressed: _action(flow.signInWithApple),
        ),
        SizedBox(height: gap),
      ],
      ProviderButton(
        key: Key('${widget.keyPrefix}-email'),
        provider: SignInProvider.email,
        label: l10n.entryContinueEmail,
        onPressed: _busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const EmailSignInScreen(),
                ),
              ),
      ),
    ];
  }
}

/// [children] from the top and [foot] at the bottom; everything scrolls when the
/// height is too short.
class _ScrollWithFoot extends StatelessWidget {
  const _ScrollWithFoot({
    required this.children,
    required this.foot,
    required this.bottom,
  });

  final List<Widget> children;
  final Widget foot;
  final double bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
            Padding(
              padding: EdgeInsets.only(top: Gaps.lg, bottom: bottom),
              child: foot,
            ),
          ],
        ),
      ),
    ),
  );
}
