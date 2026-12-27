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

import '../components/chips.dart' show StatusTone;
import '../components/instrument_chip.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/midi_status_notifier.dart';

/// Whether an instrument is plugged in. Touching it opens the choice of the
/// keyboard, so a player plugs their piano without leaving the lesson.
///
/// Drawings: `Refonte-lecon-*` ("Piano connecté").
class LessonMidiChip extends ConsumerWidget {
  const LessonMidiChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(midiStatusProvider);
    final (label, icon, tone) = status.connected != null
        ? (l10n.lessonPianoConnected, Icons.usb, StatusTone.success)
        : status.ports.isNotEmpty
        ? (l10n.midiConnecting, Icons.usb, StatusTone.warning)
        : (l10n.midiStatusNone, Icons.usb_off, null);
    return PopupMenuButton<String>(
      key: const Key('lesson-midi-chip'),
      tooltip: status.connected ?? label,
      // Ports can appear at any moment (hot-plug): re-read them exactly when
      // the learner looks.
      onOpened: () => ref.read(midiStatusProvider.notifier).refresh(),
      onSelected: (port) => ref.read(midiStatusProvider.notifier).select(port),
      itemBuilder: (context) {
        final s = ref.read(midiStatusProvider);
        return [
          if (s.ports.isEmpty)
            PopupMenuItem<String>(
              enabled: false,
              child: Text(l10n.midiNoDeviceDetected),
            ),
          for (final port in s.ports)
            CheckedPopupMenuItem<String>(
              key: Key('lesson-midi-port-$port'),
              value: port,
              checked: port == s.connected,
              child: Text(port, overflow: TextOverflow.ellipsis),
            ),
        ];
      },
      child: InstrumentChip(label: label, icon: icon, tone: tone),
    );
  }
}
