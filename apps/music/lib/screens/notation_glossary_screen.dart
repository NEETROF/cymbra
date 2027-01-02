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

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/chips.dart';
import '../components/fading_edge.dart';
import '../components/page_frame.dart';
import '../components/search_field.dart';
import '../components/sign_card.dart';
import '../components/sign_detail.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../notation/music_signs.dart';
import '../notation/notation_help_content.dart';
import '../state/instrument_context.dart';
import '../state/sign_list.dart';
import '../state/sign_player.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/app_snackbar.dart';
import '../components/text_height.dart';

/// Opens the sign list: from the help, and from an explanation bubble.
void openNotationGlossary(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const NotationGlossaryScreen()));

/// Every sign of the notation, drawn, with one of them explained and played
/// (capability `notation-help`). It follows the instrument the app presents:
/// the piano's signs or those of the drums.
class NotationGlossaryScreen extends StatelessWidget {
  const NotationGlossaryScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const RedesignTheme(child: _MissingSoundListener(child: _SignListPage()));
}

/// Says so when the sound of a sign cannot be loaded.
class _MissingSoundListener extends ConsumerWidget {
  const _MissingSoundListener({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(signPlayerProvider, (_, playback) {
      if (playback != SignPlayback.unavailable) return;
      showAppSnackBar(
        ScaffoldMessenger.of(context),
        AppLocalizations.of(context).soundfontsPreviewUnavailable,
      );
    });
    return child;
  }
}

class _SignListPage extends ConsumerWidget {
  const _SignListPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final percussion =
        ref.watch(effectiveInstrumentContextProvider) == AppInstrument.drums;
    final shown = ref.watch(signListProvider);
    final groups = listSigns(
      l10n,
      percussion: percussion,
      only: shown.group,
      query: shown.query,
    );
    // The sign explained is one of those listed.
    final listed = groups.expand((group) => group.$2);
    final selected = listed.isEmpty || listed.contains(shown.selected)
        ? shown.selected
        : listed.first;
    final list = groups.isEmpty
        ? NothingFound(
            message: l10n.signsSearchNone,
            clearLabel: l10n.helpSearchClear,
            onClear: ref.read(signListProvider.notifier).closeSearch,
          )
        : _Signs(groups: groups, selected: selected, percussion: percussion);
    final detail = _Detail(sign: selected, percussion: percussion);
    final upright = context.isUpright;
    final search = _Search(open: shown.searching, query: shown.query);

    return PageFrame(
      title: percussion ? l10n.signsTitleDrums : l10n.signsTitle,
      contentTop: upright
          ? 88
          : context.byFormat(phone: 62, tablet: 94, desktop: 102),
      trailing: upright ? null : search,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final panel = math.min(
            compact ? 316.0 : 392.0,
            constraints.maxWidth * .45,
          );
          final themes = _Themes(group: shown.group, percussion: percussion);
          if (upright) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                search,
                const SizedBox(height: 14),
                themes,
                const SizedBox(height: Gaps.lg),
                Expanded(child: list),
                Padding(
                  padding: EdgeInsets.only(bottom: PageFrame.bottomOf(context)),
                  child: SizedBox(
                    // Some of the list always stays above it.
                    height: math.min(
                      heightForText(context, 316),
                      constraints.maxHeight * .5,
                    ),
                    child: detail,
                  ),
                ),
              ],
            );
          }
          final panelBox = SizedBox(
            width: panel,
            child: Padding(
              padding: EdgeInsets.only(bottom: PageFrame.bottomOf(context)),
              child: detail,
            ),
          );
          // On a phone the detail starts beside the themes, to gain height.
          return compact
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 6,
                        children: [
                          themes,
                          Expanded(child: list),
                        ],
                      ),
                    ),
                    panelBox,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    themes,
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 24,
                        children: [
                          Expanded(child: list),
                          panelBox,
                        ],
                      ),
                    ),
                  ],
                );
        },
      ),
    );
  }
}

/// The search: a field beside the title, behind a button on a phone.
class _Search extends ConsumerWidget {
  const _Search({required this.open, required this.query});

  final bool open;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final list = ref.read(signListProvider.notifier);
    if (compact && !open) {
      // The button stands out of the margin, as the arrow does.
      return Transform.translate(
        offset: const Offset(Gaps.sm, 0),
        child: IconButton(
          key: const Key('signs-search-open'),
          onPressed: list.openSearch,
          tooltip: l10n.signsSearchHint,
          icon: const Icon(Icons.search),
        ),
      );
    }
    return SizedBox(
      width: compact ? 300 : (context.isUpright ? null : 392),
      child: SearchField(
        hint: l10n.signsSearchHint,
        clearLabel: l10n.helpSearchClear,
        query: query,
        onChanged: list.search,
        onClosed: compact ? list.closeSearch : null,
        autofocus: compact,
      ),
    );
  }
}

/// The themes, one of them in force.
class _Themes extends ConsumerWidget {
  const _Themes({required this.group, required this.percussion});

  final SignGroup? group;
  final bool percussion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: context.metrics.compact ? 6 : 10,
        children: [
          for (final value in [null, ...SignGroup.of(percussion: percussion)])
            // The theme just chosen comes to the front of the row.
            Builder(
              builder: (context) => FilterPill(
                label:
                    value?.label(l10n, percussion: percussion) ??
                    l10n.signGroupAll,
                selected: value == group,
                roomy: true,
                onPressed: () {
                  ref.read(signListProvider.notifier).show(value);
                  Scrollable.ensureVisible(
                    context,
                    duration: const Duration(milliseconds: 200),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Signs extends ConsumerWidget {
  const _Signs({
    required this.groups,
    required this.selected,
    required this.percussion,
  });

  final List<(SignGroup, List<MusicSign>)> groups;
  final MusicSign selected;
  final bool percussion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final gap = SignCard.gapOf(context);
    final headed = ref.watch(signListProvider.select((s) => s.group == null));
    return FadingEdge(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = math.max(
            1,
            (constraints.maxWidth + gap) ~/
                (SignCard.minWidthOf(context) + gap),
          );
          return CustomScrollView(
            // A theme starts from its top.
            key: ValueKey(groups.first.$1),
            slivers: [
              for (final (group, signs) in groups) ...[
                if (headed)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: group == groups.first.$1
                            ? (compact ? 0 : 4)
                            : (compact ? 12 : 30),
                        bottom: compact ? 7 : 10,
                      ),
                      child: Semantics(
                        header: true,
                        child: Text(
                          group.heading(l10n, percussion: percussion),
                          style: context.type.title(
                            compact ? TitleSize.s15 : TitleSize.s20,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: gap,
                    crossAxisSpacing: gap,
                    mainAxisExtent: SignCard.heightOf(context),
                  ),
                  itemCount: signs.length,
                  itemBuilder: (context, index) {
                    final sign = signs[index];
                    final copy = signCopy(l10n, sign, percussion: percussion);
                    return SignCard(
                      key: ValueKey(sign),
                      sign: sign,
                      name: copy.name,
                      hint: copy.hint,
                      percussion: percussion,
                      selected: sign == selected,
                      onPressed: () =>
                          ref.read(signListProvider.notifier).select(sign),
                    );
                  },
                ),
              ],
              SliverToBoxAdapter(
                child: SizedBox(
                  height:
                      FadingEdge.heightOf(context) +
                      MediaQuery.paddingOf(context).bottom,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.sign, required this.percussion});

  final MusicSign sign;
  final bool percussion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Watched also so that the sound lasts as long as the page, and no longer.
    final playback = ref.watch(signPlayerProvider);
    final (:solfege, frenchRe: _) = notationNameStyle(
      Localizations.localeOf(context),
    );
    return SignDetail(
      // Another sign is read from its top.
      key: ValueKey(sign),
      sign: sign,
      copy: signCopy(l10n, sign, percussion: percussion),
      words: (
        fa: solfege ? 'fa' : 'F',
        sol: solfege ? 'sol' : 'G',
        hiHatClosed: l10n.signHiHatClosed,
        hiHatOpen: l10n.signHiHatOpen,
      ),
      percussion: percussion,
      loading: playback == SignPlayback.loading,
      onListen: () => ref
          .read(signPlayerProvider.notifier)
          .play(sign, percussion: percussion),
    );
  }
}
