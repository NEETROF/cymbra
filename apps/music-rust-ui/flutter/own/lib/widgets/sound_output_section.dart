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

/// Stands in for the app's file: of its section of the settings, the prototype
/// has one line — *My instrument makes its own sound* — which is the app's own
/// tile, copied. The app's section also picks the output device, corrects a
/// wireless one's delay and mutes the written part (the speaker of the top bar
/// does that here, as in the prototype).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/player_notifier.dart';
import '../theme/cymbra_theme.dart';

class SoundOutputSection extends ConsumerWidget {
  const SoundOutputSection({super.key, this.title});

  /// The dialog's way of drawing a section title; this section has none.
  final Widget Function(String label)? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final data = ref.watch(playerProvider);
    final available = data.instrumentSoundsItselfAvailable;
    return SwitchListTile(
      key: const Key('instrument-sounds-itself'),
      contentPadding: EdgeInsets.zero,
      title: Text(
        l10n.instrumentSoundsItselfTitle,
        style: TextStyle(
          color: available
              ? CymbraColors.onSurface
              : CymbraColors.onSurfaceVariant,
        ),
      ),
      subtitle: Text(
        available
            ? l10n.instrumentSoundsItselfBody
            : l10n.instrumentSoundsItselfUnavailable,
        style: const TextStyle(
          color: CymbraColors.onSurfaceVariant,
          fontSize: 12,
        ),
      ),
      value: data.instrumentSoundsItself,
      onChanged: available
          ? (v) => ref
                .read(playerProvider.notifier)
                .setInstrumentSoundsItself(enabled: v)
          : null,
    );
  }
}

/// The app's listener says when an output device could not be chosen; none is
/// chosen here.
class SoundOutputListener extends StatelessWidget {
  const SoundOutputListener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
