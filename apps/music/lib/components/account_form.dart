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

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';

/// A page with a few fields, one button and what it does. On a phone the
/// fields share a line, so that they stay above the keyboard.
///
/// Drawings: `Refonte-mot-de-passe-ajouter-*`, `Refonte-connexion-compte-*`.
class AccountForm extends StatelessWidget {
  const AccountForm({
    super.key,
    required this.title,
    required this.fields,
    required this.action,
    required this.note,
  });

  final String title;

  /// Two at most.
  final List<Widget> fields;
  final Widget action;
  final String note;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Scaffold(
      backgroundColor: context.tokens.background,
      body: SafeArea(
        child: ButtonScale(
          size: ButtonSize.large,
          child: Stack(
            children: [
              Align(
                alignment: compact ? Alignment.topCenter : Alignment.center,
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 16 : 32,
                    vertical: compact ? 6 : 64,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: compact ? 800 : 440),
                    child: compact ? _phone(context) : _large(context),
                  ),
                ),
              ),
              if (!compact) const Positioned(left: 26, top: 30, child: _Back()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context, TitleSize size) => Semantics(
    header: true,
    child: Text(title, style: context.type.title(size)),
  );

  Widget _note(BuildContext context, TextSize size) =>
      Text(note, textAlign: TextAlign.center, style: context.type.muted(size));

  Widget _large(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _title(context, TitleSize.s36),
      const SizedBox(height: 36),
      for (final field in fields) ...[field, const SizedBox(height: 24)],
      action,
      const SizedBox(height: 20),
      _note(context, TextSize.s14),
    ],
  );

  Widget _phone(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const SizedBox(width: 42, child: _Back()),
          Expanded(child: _title(context, TitleSize.s22)),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 20,
        children: [for (final field in fields) Expanded(child: field)],
      ),
      const SizedBox(height: 14),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 20,
        children: [
          Expanded(child: _note(context, TextSize.s13)),
          Expanded(child: action),
        ],
      ),
    ],
  );
}

class _Back extends StatelessWidget {
  const _Back();

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.arrow_back),
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onPressed: () => Navigator.maybePop(context),
  );
}
