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

import '../layout/device_class.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'segmented_tabs.dart';

/// One place of the [AreaRail].
@immutable
class RailEntry {
  const RailEntry({
    this.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.current = false,
  });

  final Key? key;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool current;
}

/// The instrument switch of the [AreaRail].
@immutable
class RailInstruments {
  const RailInstruments({required this.entries, required this.semanticLabel});

  /// Every instrument, one of them current. Tapping the phone's single button
  /// goes to the next one.
  final List<RailEntry> entries;
  final String semanticLabel;
}

/// The menu on the left of every main screen: the areas, then the instrument
/// switch and, on larger screens, the profile. A phone has the profile at the
/// top of the home instead.
///
/// Drawings: every `Refonte-*` with a menu, among them `Refonte-accueil-*` and
/// `Refonte-batterie-accueil-*` (without Path).
class AreaRail extends StatelessWidget {
  const AreaRail({
    super.key,
    required this.entries,
    required this.account,
    this.settings,
    this.instruments,
  });

  final List<RailEntry> entries;
  final RailEntry account;

  /// Beside the sign-in of a guest; a player has the settings in the profile.
  final RailEntry? settings;

  /// Absent when there is only one instrument to choose.
  final RailInstruments? instruments;

  @override
  Widget build(BuildContext context) => Material(
    color: context.tokens.surface,
    child: context.metrics.compact
        ? _PhoneRail(entries: entries, instruments: instruments)
        : _LargeRail(
            entries: entries,
            instruments: instruments,
            account: account,
            settings: settings,
          ),
  );
}

class _PhoneRail extends StatelessWidget {
  const _PhoneRail({required this.entries, required this.instruments});

  final List<RailEntry> entries;
  final RailInstruments? instruments;

  static const double _entryHeight = 56;
  static const double _gap = 6;

  @override
  Widget build(BuildContext context) {
    final instruments = this.instruments;
    // The camera cut-out side is part of the rail, as drawn.
    final inset = math.max(MediaQuery.paddingOf(context).left, Gaps.xs);
    return SizedBox(
      width: inset + 74,
      child: Padding(
        padding: EdgeInsets.only(left: inset, right: 2),
        child: LayoutBuilder(
          builder: (context, box) {
            // The drawn phone is 440 high. A lower one keeps the size of the
            // entries and gives up the space around them.
            final count = entries.length + (instruments == null ? 0 : 1);
            final spare = box.maxHeight - count * _entryHeight;
            final margin = (spare / 4).clamp(0.0, 18.0);
            final gap = entries.isEmpty
                ? 0.0
                : ((spare - 2 * margin) / entries.length).clamp(0.0, _gap);
            return Padding(
              padding: EdgeInsets.symmetric(vertical: margin),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        spacing: gap,
                        children: [
                          for (final entry in entries) _PhoneEntry(entry),
                        ],
                      ),
                    ),
                  ),
                  if (instruments != null) _button(instruments),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _button(RailInstruments instruments) {
    final all = instruments.entries;
    final at = all.indexWhere((entry) => entry.current);
    return _PhoneEntry(
      RailEntry(
        key: all[at].key,
        icon: all[at].icon,
        label: all[at].label,
        onTap: all[(at + 1) % all.length].onTap,
      ),
      semanticLabel: instruments.semanticLabel,
    );
  }
}

class _PhoneEntry extends StatelessWidget {
  _PhoneEntry(this.entry, {this.semanticLabel}) : super(key: entry.key);

  final RailEntry entry;

  /// Set for the instrument button, which is not an area.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = entry.current
        ? tokens.accent
        : semanticLabel == null
        ? tokens.mutedText
        : tokens.text;
    return _EntryInk(
      entry: entry,
      semanticLabel: semanticLabel,
      child: SizedBox(
        height: _PhoneRail._entryHeight,
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 2,
          children: [
            Icon(entry.icon, size: 24, color: color),
            Text(
              entry.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // The entry has a fixed size; the full label is read aloud.
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.15),
              style: context.type.text(
                TextSize.s11,
                weight: FontWeight.w600,
                color: color,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LargeRail extends StatelessWidget {
  const _LargeRail({
    required this.entries,
    required this.instruments,
    required this.account,
    required this.settings,
  });

  final List<RailEntry> entries;
  final RailInstruments? instruments;
  final RailEntry account;
  final RailEntry? settings;

  @override
  Widget build(BuildContext context) {
    final instruments = this.instruments;
    final top = math.max(36.0, MediaQuery.paddingOf(context).top + 20);
    return SizedBox(
      // The largest tablets have the size class of a desktop, not its rail.
      width: isDesktopOrWebPlatform ? 216 : 200,
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, top - 12, 14, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 40,
              child: Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Text(
                  'Cymbra',
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: context.type.title(TitleSize.s28),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  spacing: 6,
                  children: [
                    for (final entry in entries)
                      _LargeEntry(
                        entry,
                        size: TextSize.s16,
                        gap: 14,
                        iconSize: 24,
                      ),
                  ],
                ),
              ),
            ),
            if (instruments != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gaps.lg),
                child: Semantics(
                  container: true,
                  label: instruments.semanticLabel,
                  child: SegmentedTabs<RailEntry>(
                    key: instruments.entries.first.key,
                    values: instruments.entries,
                    selected: instruments.entries.firstWhere((e) => e.current),
                    labelOf: (entry) => entry.label,
                    onSelected: (entry) => entry.onTap(),
                    onCard: true,
                    expand: true,
                    textSize: TextSize.s14,
                  ),
                ),
              ),
            if (settings case final settings?)
              Row(
                children: [
                  Expanded(child: _accountEntry(context, beside: true)),
                  IconButton(
                    key: settings.key,
                    icon: Icon(settings.icon, size: 24),
                    color: context.tokens.text,
                    tooltip: settings.label,
                    onPressed: settings.onTap,
                  ),
                ],
              )
            else
              _accountEntry(context),
          ],
        ),
      ),
    );
  }

  Widget _accountEntry(BuildContext context, {bool beside = false}) =>
      _LargeEntry(
        account,
        size: TextSize.s15,
        gap: beside ? 8 : 12,
        iconSize: 22,
        weight: FontWeight.w600,
        color: context.tokens.text,
        beside: beside,
      );
}

class _LargeEntry extends StatelessWidget {
  _LargeEntry(
    this.entry, {
    required this.size,
    required this.gap,
    required this.iconSize,
    this.weight,
    this.color,
    this.beside = false,
  }) : super(key: entry.key);

  final RailEntry entry;
  final TextSize size;
  final double gap;
  final double iconSize;

  /// When not the current one.
  final FontWeight? weight;
  final Color? color;

  /// Something stands on its right: its margins are smaller, and its label is
  /// made smaller rather than cut.
  final bool beside;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = entry.current
        ? tokens.accent
        : this.color ?? tokens.mutedText;
    final label = Text(
      entry.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.text(
        size,
        weight: entry.current ? FontWeight.w700 : weight ?? FontWeight.w500,
        color: color,
      ),
    );
    return _EntryInk(
      entry: entry,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: beside
              ? const EdgeInsets.only(left: 10)
              : const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            spacing: gap,
            children: [
              Icon(entry.icon, size: iconSize, color: color),
              Expanded(
                child: beside
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: label,
                      )
                    : label,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The soft background of the current entry, the touch and the spoken label.
class _EntryInk extends StatelessWidget {
  const _EntryInk({
    required this.entry,
    required this.child,
    this.semanticLabel,
  });

  final RailEntry entry;
  final String? semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CymbraMetrics.entry);
    return Semantics(
      button: true,
      selected: entry.current,
      label: semanticLabel ?? entry.label,
      onTap: entry.onTap,
      excludeSemantics: true,
      child: Material(
        color: entry.current ? context.tokens.accentSoft : Colors.transparent,
        borderRadius: radius,
        child: InkWell(onTap: entry.onTap, borderRadius: radius, child: child),
      ),
    );
  }
}
