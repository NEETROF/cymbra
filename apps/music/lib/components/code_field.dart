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
import 'package:flutter/services.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'labelled_field.dart';

final _uuid = RegExp(
  '[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}',
  caseSensitive: false,
);

/// The code inside [text], when someone copied more than the code itself.
String codeIn(String text) => _uuid.firstMatch(text)?[0] ?? text.trim();

/// The field for the code received by e-mail, with a button that pastes it: the
/// code is 36 letters and digits long, nobody types it.
///
/// Drawings: `Refonte-connexion-code-*`, `Refonte-connexion-oubli-code-*`.
class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    this.fieldKey,
    this.onSubmitted,
    this.alone = false,
  });

  final TextEditingController controller;
  final Key? fieldKey;
  final ValueChanged<String>? onSubmitted;

  /// The only field of the page: a little taller where there is room.
  final bool alone;

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text case final text? when text.trim().isNotEmpty) {
      controller.text = codeIn(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return LabelledField(
      label: l10n.fieldReceivedCode,
      controller: controller,
      fieldKey: fieldKey,
      // Letters and digits: a number pad cannot type it.
      keyboardType: TextInputType.text,
      textInputAction: onSubmitted == null
          ? TextInputAction.next
          : TextInputAction.done,
      onSubmitted: onSubmitted,
      minHeight: compact ? 52 : (alone ? 64 : 58),
      textSize: compact ? TextSize.s13 : TextSize.s14,
      trailing: Padding(
        padding: const EdgeInsets.only(right: Gaps.xs),
        child: ButtonScale(
          size: ButtonSize.small,
          child: TextButton(
            key: const Key('code-paste'),
            onPressed: _paste,
            child: Text(l10n.codePaste),
          ),
        ),
      ),
    );
  }
}
