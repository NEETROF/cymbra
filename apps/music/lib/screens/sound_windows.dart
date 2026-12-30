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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/form_window.dart';
import '../components/message_dialog.dart';
import '../components/picture_window.dart';
import '../components/points.dart';
import '../components/window_blocks.dart';
import '../l10n/gen/app_localizations.dart';
import '../painters/sound_picture_painter.dart';
import '../state/imported_soundfonts.dart';
import '../state/piano_catalog.dart';
import '../state/reward_shop_notifier.dart';
import '../state/sound_audition.dart';
import '../state/sound_library.dart';
import '../state/sound_shelf.dart';
import '../theme/cymbra_metrics.dart';

/// The windows of the Sounds screen (change: restyle-music-app).
///
/// Drawings: `Refonte-sons-debloquer-*`, `Refonte-batterie-sons-debloquer-*`,
/// `Refonte-sons-proposes-*`, `Refonte-son-*`, `Refonte-proposer-son-*`.

/// Name of [sound]: that of its model, or its own.
String soundName(AppLocalizations l10n, ShelfSound sound) => sound.namedByModel
    ? l10n.soundModelName(sound.model.key)
    : sound.entry.label;

/// Where [sound] comes from, in a few words. [short] is for a phone, where the
/// line has little room.
String? soundDetail(
  AppLocalizations l10n,
  ShelfSound sound, {
  bool short = false,
}) {
  final entry = sound.entry;
  if (!sound.usable) return l10n.instrumentDrums;
  if (sound.added) return l10n.soundsAddedByYou;
  final contributor = entry.contributorCredit;
  final author = entry.attribution?.trim() ?? '';
  // A licence may require its author: whoever proposed the sound never hides it.
  final credit = author.isNotEmpty
      ? author
      : (contributor == null
            ? null
            : l10n.soundfontContributorCredit(contributor));
  if (sound.unlocked && credit == null) {
    return short ? l10n.soundsUnlockedShort : l10n.soundsUnlocked;
  }
  final source =
      credit ?? (entry.label == soundName(l10n, sound) ? null : entry.label);
  final licence = _licenceName(entry.license);
  if (source == null || licence == null) return source ?? licence;
  if (short && licence == 'CC0') return source;
  // The version of the licence does not fit on a phone.
  return short && licence.startsWith('CC-BY')
      ? '$source, ${licence.split(' ').first}'
      : '$source · $licence';
}

String? _licenceName(String? licence) {
  if (licence == null || licence.trim().isEmpty) return null;
  return licence.startsWith('CC0') ? 'CC0' : licence;
}

/// Asks whether to spend points on [sound].
class UnlockSoundWindow extends ConsumerWidget {
  const UnlockSoundWindow({super.key, required this.sound});

  final ShelfSound sound;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final price = sound.price ?? 0;
    final points = ref.watch(spendablePointsProvider);
    final audition = ref.watch(soundAuditionProvider);
    final playing = audition.playingId == sound.id;
    final listen = QuietAction(
      key: const Key('sound-unlock-listen'),
      icon: playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
      label: playing
          ? l10n.soundfontsStop
          : (compact ? l10n.soundsListenFirst : l10n.soundfontsPlay),
      onPressed: canListenTo(sound, audition)
          ? () => ref.read(soundAuditionProvider.notifier).toggle(sound)
          : null,
    );
    return PictureWindow(
      picture: soundPicturePainter(
        sound.model,
        octaves: compact ? 1 : 2,
        keysTop: compact ? .16 : .2,
      ),
      title: l10n.soundUnlockTitle(
        sound.namedByModel ? sound.model.key : '',
        soundName(l10n, sound),
      ),
      text: soundDetail(l10n, sound),
      leading: compact ? null : listen,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.soundsNotNow),
        ),
        FilledButton.icon(
          key: const Key('sound-unlock'),
          onPressed: () {
            unawaited(ref.read(rewardShopProvider.notifier).redeem(sound.id));
            Navigator.of(context).pop();
          },
          icon: const Icon(Icons.lock_open_rounded),
          label: Text(l10n.soundfontsUnlock),
        ),
      ],
      children: [
        PriceBox(
          price: l10n.soundsPoints(price),
          balance: points == null ? null : l10n.soundsBalance(points),
          left: points == null ? null : l10n.soundsLeft(points - price),
        ),
        if (compact)
          Padding(
            padding: const EdgeInsets.only(top: Gaps.sm),
            child: Align(alignment: Alignment.centerLeft, child: listen),
          ),
      ],
    );
  }
}

/// Whether [sound] has something to be heard: a locked one needs a clip on the
/// server.
bool canListenTo(ShelfSound sound, SoundAuditionState audition) =>
    sound.usable &&
    (!sound.locked ||
        (sound.entry.hasPreview &&
            !audition.withoutExample.contains(sound.id)));

/// Names the file just picked, or says that it cannot be used.
class AddSoundWindow extends ConsumerStatefulWidget {
  const AddSoundWindow({super.key});

  @override
  ConsumerState<AddSoundWindow> createState() => _AddSoundWindowState();
}

class _AddSoundWindowState extends ConsumerState<AddSoundWindow> {
  final _name = TextEditingController();

  /// The name taken from the file, until the player writes another.
  String? _suggested;

  /// The last file, still shown while the window goes away.
  SoundPick? _pick;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pickFile() =>
      unawaited(ref.read(soundLibraryProvider.notifier).pickFile());

  void _add() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    unawaited(ref.read(soundLibraryProvider.notifier).add(name));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pick = _pick =
        ref.watch(soundLibraryProvider.select((s) => s.pick)) ?? _pick;
    switch (pick) {
      case null:
        return const SizedBox.shrink();
      case RefusedSoundPick(:final fileName):
        return FormWindow(
          title: l10n.soundsBadFileTitle,
          text: l10n.soundsBadFileText,
          width: 600,
          phoneWidth: 560,
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.proposeCancel),
            ),
            FilledButton(
              onPressed: _pickFile,
              child: Text(l10n.soundsOtherFile),
            ),
          ],
          children: [
            WindowNote(
              icon: Icons.error_outline,
              title: fileName ?? l10n.soundsBadFileFormat,
              text: fileName == null ? null : l10n.soundsBadFileFormat,
              error: true,
            ),
          ],
        );
      case AcceptedSoundPick(:final file):
        if (_suggested != file.suggestedLabel) {
          if (_name.text.trim().isEmpty || _name.text == _suggested) {
            _name.text = file.suggestedLabel;
          }
          _suggested = file.suggestedLabel;
        }
        final size = file.bytes.length / (1024 * 1024);
        return FormWindow(
          title: l10n.soundsAdd,
          text: l10n.soundsAddText,
          width: 600,
          phoneWidth: 560,
          actions: [
            OutlinedButton(
              onPressed: _pickFile,
              child: Text(l10n.soundsChangeFile),
            ),
            ListenableBuilder(
              listenable: _name,
              builder: (context, _) => FilledButton(
                key: const Key('sound-add'),
                onPressed: _name.text.trim().isEmpty ? null : _add,
                child: Text(l10n.soundfontsAdd),
              ),
            ),
          ],
          children: [
            WindowNote(
              icon: Icons.insert_drive_file_outlined,
              title: file.fileName,
              text: l10n.soundsFileSize(size < 1 ? '< 1' : '${size.round()}'),
            ),
            WindowField(
              label: l10n.soundsName,
              controller: _name,
              onSubmitted: (_) => _add(),
            ),
          ],
        );
    }
  }
}

/// Gives another name to a sound the player added.
class RenameSoundWindow extends ConsumerStatefulWidget {
  const RenameSoundWindow({super.key, required this.entry});

  final PianoEntry entry;

  @override
  ConsumerState<RenameSoundWindow> createState() => _RenameSoundWindowState();
}

class _RenameSoundWindowState extends ConsumerState<RenameSoundWindow> {
  late final _name = TextEditingController(text: widget.entry.label);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _rename() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    unawaited(
      ref
          .read(importedSoundFontsProvider.notifier)
          .rename(widget.entry.id, name),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FormWindow(
      title: l10n.soundsRenameTitle,
      width: 560,
      phoneWidth: 520,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.proposeCancel),
        ),
        ListenableBuilder(
          listenable: _name,
          builder: (context, _) => FilledButton(
            key: const Key('sound-rename'),
            onPressed: _name.text.trim().isEmpty ? null : _rename,
            child: Text(l10n.soundfontsRename),
          ),
        ),
      ],
      children: [
        WindowField(
          label: l10n.soundsName,
          controller: _name,
          autofocus: true,
          onSubmitted: (_) => _rename(),
        ),
      ],
    );
  }
}

/// Asks before deleting a sound the player added.
class DeleteSoundWindow extends ConsumerWidget {
  const DeleteSoundWindow({super.key, required this.entry});

  final PianoEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return FormWindow(
      title: l10n.soundsDeleteTitle(entry.label),
      text: l10n.soundsDeleteText,
      width: 600,
      phoneWidth: 540,
      closable: false,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.soundsKeep),
        ),
        DangerButton(
          key: const Key('sound-delete'),
          label: l10n.soundsDelete,
          onPressed: () {
            unawaited(
              ref.read(importedSoundFontsProvider.notifier).remove(entry.id),
            );
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}

/// The licences one can propose a sound under: as the server knows them, then
/// their usual short name.
enum _Licence {
  free('CC0-1.0', 'CC0'),
  credit('CC-BY 4.0', 'CC BY'),
  shareAlike('CC-BY-SA 4.0', 'CC BY-SA');

  const _Licence(this.wire, this.short);

  final String wire;
  final String short;

  String label(AppLocalizations l10n) => switch (this) {
    free => l10n.soundsLicenceFree,
    credit => l10n.soundsLicenceCredit,
    shareAlike => l10n.soundsLicenceShareAlike,
  };
}

/// Proposes a sound to everyone, or proposes it again after a refusal.
class ProposeSoundWindow extends ConsumerStatefulWidget {
  const ProposeSoundWindow({super.key, required this.entry});

  final PianoEntry entry;

  @override
  ConsumerState<ProposeSoundWindow> createState() => _ProposeSoundWindowState();
}

class _ProposeSoundWindowState extends ConsumerState<ProposeSoundWindow> {
  final _author = TextEditingController();
  final _whatChanged = TextEditingController();
  _Licence _licence = _Licence.credit;
  bool _allowed = false;

  bool get _again => widget.entry.proposalStatus == 'rejected';

  bool get _ready =>
      _allowed && (!_again || _whatChanged.text.trim().isNotEmpty);

  @override
  void dispose() {
    _author.dispose();
    _whatChanged.dispose();
    super.dispose();
  }

  void _propose() {
    unawaited(
      ref
          .read(soundLibraryProvider.notifier)
          .propose(
            widget.entry.id,
            licence: _licence.wire,
            author: _author.text.trim(),
            whatChanged: _again ? _whatChanged.text.trim() : null,
          ),
    );
    Navigator.of(context).pop();
  }

  void _setLicence(_Licence licence) => setState(() => _licence = licence);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final right = WindowCheck(
      label: l10n.soundsRight,
      value: _allowed,
      onChanged: (value) => setState(() => _allowed = value),
    );
    return FormWindow(
      title: _again ? l10n.soundsProposeAgain : l10n.soundsPropose,
      text: _again ? null : l10n.soundsProposeText,
      width: 660,
      phoneWidth: 732,
      side: _again
          ? [
              WindowPicker<_Licence>(
                label: l10n.soundsLicence,
                values: _Licence.values,
                selected: _licence,
                labelOf: (value) =>
                    l10n.soundsLicenceNamed(value.label(l10n), value.short),
                onSelected: _setLicence,
              ),
              right,
            ]
          : [WindowField(label: l10n.soundsAuthor, controller: _author), right],
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.proposeCancel),
        ),
        ListenableBuilder(
          listenable: _whatChanged,
          builder: (context, _) => FilledButton(
            key: const Key('sound-propose'),
            onPressed: _ready ? _propose : null,
            child: Text(_again ? l10n.soundsProposeAgain : l10n.proposeSubmit),
          ),
        ),
      ],
      children: _again
          ? [
              WindowNote(
                icon: Icons.error_outline,
                title: _refusal(l10n, widget.entry),
                text: l10n.soundsModerator,
                error: true,
              ),
              WindowField(
                label: l10n.soundsWhatChanged,
                controller: _whatChanged,
                large: true,
              ),
            ]
          : [
              WindowChoices<_Licence>(
                choices: [
                  for (final licence in _Licence.values)
                    (
                      value: licence,
                      label: licence.label(l10n),
                      detail: licence.short,
                    ),
                ],
                selected: _licence,
                onSelected: _setLicence,
              ),
            ],
    );
  }
}

String _refusal(AppLocalizations l10n, PianoEntry entry) =>
    switch (entry.proposalRejectionReason?.trim()) {
      final reason? when reason.isNotEmpty => l10n.soundsRefused(reason),
      _ => l10n.soundsRefusedPlain,
    };

/// What became of the sounds the player proposed.
class ProposedSoundsWindow extends ConsumerWidget {
  const ProposedSoundsWindow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return FormWindow(
      title: l10n.soundsProposed,
      width: 640,
      phoneWidth: 600,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.soundsClose),
        ),
      ],
      children: [
        WindowList(
          lines: [
            for (final entry in ref.watch(proposedSoundsProvider))
              switch (entry.proposalStatus) {
                'accepted' => (
                  icon: Icons.check_circle,
                  title: entry.label,
                  text: l10n.soundsAccepted,
                ),
                'rejected' => (
                  icon: Icons.close,
                  title: entry.label,
                  text: _refusal(l10n, entry),
                ),
                _ => (
                  icon: Icons.schedule,
                  title: entry.label,
                  text: l10n.soundsPending,
                ),
              },
          ],
        ),
      ],
    );
  }
}

/// Opens [window] over the Sounds screen.
Future<void> showSoundWindow(BuildContext context, Widget window) =>
    showCymbraDialog<void>(context, builder: (_) => window);
