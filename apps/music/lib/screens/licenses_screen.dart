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

import '../components/list_detail.dart';
import '../components/page_frame.dart';
import '../components/state_panels.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/software_licences.dart';
import '../theme/redesign_theme.dart';

/// The projects the app uses, and the full text of the licence of each.
///
/// Drawings: `Refonte-licences-*`.
class LicensesScreen extends ConsumerStatefulWidget {
  const LicensesScreen({super.key});

  @override
  ConsumerState<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends ConsumerState<LicensesScreen> {
  int _current = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RedesignTheme(
      child: PageFrame(
        title: l10n.licensesTitle,
        child: ref
            .watch(softwareLicencesProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Align(
                alignment: Alignment.topCenter,
                child: NoticeBanner(
                  icon: Icons.article_outlined,
                  title: l10n.licensesTitle,
                  text: l10n.licensesError,
                ),
              ),
              data: (projects) => projects.isEmpty
                  ? const SizedBox.shrink()
                  : ListDetail(
                      count: projects.length,
                      selected: _current,
                      nameOf: (index) => projects[index].name,
                      valueOf: (index) =>
                          l10n.licensesCount(projects[index].texts.length),
                      onSelected: (index) => setState(() => _current = index),
                      title: projects[_current].name,
                      texts: [
                        for (final text in projects[_current].texts)
                          (heading: licenceName(text), body: text),
                      ],
                    ),
            ),
      ),
    );
  }
}
