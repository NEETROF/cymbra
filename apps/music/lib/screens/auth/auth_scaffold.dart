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

import '../../components/brand_panel.dart';
import '../../components/buttons.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../theme/cymbra_metrics.dart';
import '../../theme/cymbra_theme.dart';
import '../../theme/cymbra_tokens.dart';
import '../../theme/cymbra_type.dart';
import '../../theme/redesign_theme.dart';

/// Route name of the invitation screen, so that the end of a sign-in stops at
/// this route instead of going back to the start of the app.
const String signInInvitationRouteName = 'sign-in-invitation';

/// Leaves the pages of a finished sign-in: back to the invitation that opened
/// them (which then resumes what the player was doing), else to the first page.
///
/// Does nothing when the page of [context] is already closed, because the
/// invitation may have closed everything above it first.
void leaveAuthPages(BuildContext context) {
  if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
  Navigator.of(context).popUntil(
    (route) =>
        route.isFirst || route.settings.name == signInInvitationRouteName,
  );
}

/// Shared themed layout for the auth flow screens: a titled app bar over a
/// centered, width-constrained column. Keeps the email/onboarding screens
/// visually consistent with the entry screen.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CymbraColors.background,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: CymbraColors.surfaceContainerLowest,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An ivory panel on the left, the content on the right. The panel leaves when
/// the window is too narrow for both. The keyboard takes its room from the
/// content only: the panel keeps its size behind it.
///
/// Drawings: `Refonte-connexion-texte-*`, `Refonte-connexion-email-*`.
class AuthPanelLayout extends StatelessWidget {
  const AuthPanelLayout({super.key, required this.panel, required this.child});

  final Widget panel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final panel = _BehindKeyboard(
              keyboard: keyboard,
              child: this.panel,
            );
            if (width < (compact ? 560 : 900)) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: child,
              );
            }
            if (compact) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 424,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 0, 14),
                      child: panel,
                    ),
                  ),
                  Expanded(
                    flex: 408,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 26, right: 16),
                      child: child,
                    ),
                  ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 28, 0, 28),
                    child: panel,
                  ),
                ),
                SizedBox(width: width < 1360 ? width / 2 : 680, child: child),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Gives [child] the height it has without the keyboard.
class _BehindKeyboard extends StatelessWidget {
  const _BehindKeyboard({required this.keyboard, required this.child});

  final double keyboard;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final height = constraints.maxHeight + keyboard;
      return OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: height,
        maxHeight: height,
        child: child,
      );
    },
  );
}

/// A page of the sign-in flow that asks for something: a title, one or two
/// fields and one action.
///
/// On a phone the fields sit side by side, with the action right under them, so
/// that everything stays above the keyboard.
///
/// Drawings: `Refonte-connexion-email-*`, `Refonte-connexion-compte-*`,
/// `Refonte-connexion-code-*`, `Refonte-connexion-oubli*`.
class AuthFormPage extends StatelessWidget {
  const AuthFormPage({
    super.key,
    required this.title,
    required this.fields,
    required this.submit,
    this.notice,
    this.intro,
    this.underFields,
    this.secondary,
  });

  final String title;

  /// Good news to read before the fields; at the end of the title on a phone.
  final Widget? notice;

  /// What the page is for, or where the code went.
  final Widget? intro;

  /// One or two fields.
  final List<Widget> fields;

  /// A quiet action tied to the last field.
  final Widget? underFields;
  final Widget submit;

  /// Another action, or the legal line.
  final Widget? secondary;

  @override
  Widget build(BuildContext context) => RedesignTheme(
    child: Builder(
      builder: (context) => ButtonScale(
        size: ButtonSize.form,
        child: AutofillGroup(
          child: context.metrics.compact
              ? _PhoneForm(page: this)
              : AuthPanelLayout(
                  panel: const BrandPanel(),
                  child: _LargeForm(page: this),
                ),
        ),
      ),
    ),
  );
}

class _LargeForm extends StatelessWidget {
  const _LargeForm({required this.page});

  final AuthFormPage page;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: Center(
        child: SizedBox(
          width: 440,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  top: (constraints.maxHeight * .4545 - 225.5).clamp(100, 260),
                  bottom: 40,
                ),
                child: _content(context),
              ),
              Positioned(
                top: constraints.maxHeight > 960 ? 50 : 30,
                left: -16,
                child: const _Back(),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(page.title, style: context.type.title(TitleSize.s38)),
      if (page.notice case final notice?) ...[
        const SizedBox(height: 11),
        notice,
      ],
      if (page.intro case final intro?) ...[
        const SizedBox(height: 15),
        DefaultTextStyle(
          style: context.type.muted(TextSize.s18, height: 26 / 18),
          child: intro,
        ),
      ],
      SizedBox(
        height: page.notice != null
            ? 17
            : page.intro == null
            ? 37
            : page.fields.length == 1
            ? 29
            : 49,
      ),
      for (final (i, field) in page.fields.indexed) ...[
        if (i > 0) const SizedBox(height: 23),
        field,
      ],
      if (page.underFields case final action?) ...[
        const SizedBox(height: 6),
        // The words, not the button around them, end with the field.
        Transform.translate(
          offset: const Offset(16, 0),
          child: Align(alignment: Alignment.centerRight, child: action),
        ),
        const SizedBox(height: 16),
      ] else
        const SizedBox(height: 26),
      page.submit,
      if (page.secondary case final secondary?) ...[
        const SizedBox(height: 14),
        Center(child: secondary),
      ],
    ],
  );
}

class _PhoneForm extends StatelessWidget {
  const _PhoneForm({required this.page});

  final AuthFormPage page;

  @override
  Widget build(BuildContext context) {
    final alone = page.fields.length == 1;
    final left = [?page.underFields, ?page.secondary];
    final title = Text(page.title, style: context.type.title(TitleSize.s22));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Transform.translate(
                    offset: const Offset(-10, 0),
                    child: const _Back(),
                  ),
                  if (page.notice case final notice?) ...[
                    title,
                    const SizedBox(width: 24),
                    Expanded(child: notice),
                  ] else
                    Flexible(child: title),
                ],
              ),
              if (page.intro case final intro?)
                Padding(
                  padding: EdgeInsets.only(top: alone ? 4 : 0, bottom: 8),
                  child: DefaultTextStyle(
                    style: context.type.muted(
                      alone ? TextSize.s14 : TextSize.s13,
                    ),
                    child: intro,
                  ),
                )
              else
                const SizedBox(height: Gaps.lg),
              _TwoColumns(
                left: page.fields.first,
                right: alone
                    // Level with the box of the field, under its name.
                    ? Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: page.submit,
                      )
                    : page.fields.last,
              ),
              const SizedBox(height: Gaps.md),
              if (alone)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: page.secondary,
                )
              else
                _TwoColumns(
                  centred: true,
                  left: Row(
                    spacing: Gaps.lg,
                    children: [for (final part in left) Flexible(child: part)],
                  ),
                  right: page.submit,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TwoColumns extends StatelessWidget {
  const _TwoColumns({
    required this.left,
    required this.right,
    this.centred = false,
  });

  /// Fields line up by their names, actions by their middle.
  final bool centred;

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: centred
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    spacing: Gaps.xl,
    children: [
      Expanded(child: left),
      Expanded(child: right),
    ],
  );
}

class _Back extends StatelessWidget {
  const _Back();

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: CymbraMetrics.touch,
    child: IconButton(
      key: const Key('auth-back'),
      onPressed: () => Navigator.maybePop(context),
      icon: Icon(Icons.arrow_back, size: context.metrics.compact ? 24 : 26),
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    ),
  );
}

/// The main action of a form, with a wheel while it is running.
class AuthSubmit extends StatelessWidget {
  const AuthSubmit({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final bool busy;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: Gaps.sm,
            children: [
              if (icon case final icon?) Icon(icon, size: 24),
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          ),
  );
}

/// Asks for another code.
class ResendButton extends StatelessWidget {
  const ResendButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ButtonScale(
    size: ButtonSize.medium,
    child: TextButton(
      onPressed: onPressed,
      child: Text(AppLocalizations.of(context).otpResend),
    ),
  );
}

/// [text] with [strong] in the stronger colour, wherever the language puts it.
class EmphasisText extends StatelessWidget {
  const EmphasisText(this.text, {super.key, required this.strong});

  final String text;
  final String strong;

  @override
  Widget build(BuildContext context) {
    final at = text.indexOf(strong);
    if (at < 0) return Text(text);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(
            text: strong,
            style: emphasis(color: context.tokens.text),
          ),
          TextSpan(text: text.substring(at + strong.length)),
        ],
      ),
    );
  }
}
