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

import '../../components/brand_panel.dart';
import '../../components/language_menu.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/app_language.dart';
import '../../state/app_locale.dart';
import '../../state/session_notifier.dart';
import '../../theme/cymbra_metrics.dart';
import 'auth_choice_page.dart';

/// The launch entry experience (spec: "Account entry is the launch experience"):
/// Google, Apple, email, or play without an account. Shown only when the session
/// is `unauthenticated`.
///
/// Drawings: `Refonte-connexion-texte-*`.
class EntryScreen extends ConsumerWidget {
  const EntryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return AuthChoicePage(
      keyPrefix: 'entry',
      panel: const BrandPanel(),
      corner: LanguageMenu(
        current:
            AppLanguage.fromCode(ref.watch(appLocaleProvider).languageCode) ??
            AppLanguage.en,
        onSelected: ref.read(appLocaleProvider.notifier).select,
      ),
      title: l10n.entryTitle,
      text: context.metrics.compact ? l10n.entryTextShort : l10n.entryText,
      wayOut: l10n.entryContinueGuest,
      onWayOut: ref.read(sessionNotifierProvider.notifier).continueAsGuest,
      note: l10n.entryGuestNote,
    );
  }
}
