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

import '../l10n/gen/app_localizations.dart';
import '../state/app_language.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// The current language, by its own name; opens the list of the others.
///
/// A window rather than a menu under the button: menus flicker on iPad.
///
/// Drawings: `Refonte-connexion-texte-*` (top right).
class LanguageMenu extends StatelessWidget {
  const LanguageMenu({
    super.key,
    required this.current,
    required this.onSelected,
  });

  final AppLanguage current;
  final ValueChanged<AppLanguage> onSelected;

  Future<void> _choose(BuildContext context) async {
    final picked = await showDialog<AppLanguage>(
      context: context,
      builder: (_) => _LanguageList(current: current),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Tooltip(
      message: AppLocalizations.of(context).settingsCategoryLanguage,
      child: TextButton(
        onPressed: () => _choose(context),
        style:
            cymbraButtonStyle(
              tokens,
              context.metrics,
              size: ButtonSize.small,
              background: Colors.transparent,
              foreground: tokens.text,
            ).copyWith(
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: Gaps.sm),
              ),
              textStyle: WidgetStatePropertyAll(
                context.type.text(
                  compact ? TextSize.s14 : TextSize.s16,
                  weight: FontWeight.w600,
                ),
              ),
            ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Gaps.sm,
          children: [
            Icon(Icons.language, size: 22, color: tokens.mutedText),
            Text(current.nativeName),
            Icon(Icons.expand_more, size: 18, color: tokens.mutedText),
          ],
        ),
      ),
    );
  }
}

class _LanguageList extends StatelessWidget {
  const _LanguageList({required this.current});

  final AppLanguage current;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SimpleDialog(
      title: Text(
        AppLocalizations.of(context).settingsCategoryLanguage,
        style: context.type.title(TitleSize.s24),
      ),
      children: [
        for (final language in AppLanguage.values)
          Semantics(
            selected: language == current,
            button: true,
            child: SimpleDialogOption(
              key: Key('language-${language.code}'),
              onPressed: () => Navigator.pop(context, language),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        language.nativeName,
                        style: context.type.text(
                          TextSize.s16,
                          weight: FontWeight.w600,
                          color: language == current
                              ? tokens.accent
                              : tokens.text,
                        ),
                      ),
                    ),
                    if (language == current)
                      Icon(Icons.check, color: tokens.accent),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
