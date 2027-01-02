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

import 'dart:convert';
import 'dart:async';
import 'dart:io' show Directory, File;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../analytics/usage_actions.dart';
import '../services/preferences_service.dart';
import '../services/private_soundfont_service.dart';
import '../services/soundfont_importer.dart';
import '../services/soundfont_storage.dart';
import '../src/rust/api/audio.dart' show SoundFontFamilyEvidence;
import 'music_data_epoch.dart';
import 'music_data_erasure.dart';
import 'piano_catalog.dart';
import 'session_notifier.dart';
import 'session_state.dart';
import 'usage_tracking_notifier.dart';

part 'imported_soundfonts.g.dart';

/// The user's imported SoundFonts (all [PianoKind.user]), persisted so they
/// survive relaunches. An [AsyncNotifier] so its `.future` is a first-class
/// restore signal — the selection notifier awaits it before validating a
/// persisted selection, so a selected import is never mistaken for an unknown id
/// during the startup window (and no public getter is needed).
///
/// The catalog is the union of the built-ins and this list; the picker's
/// "Add SoundFont…" and remove affordances drive it. When a currently-selected
/// import is removed, the selection notifier reacts to the catalog change and
/// falls back to the default — this notifier never pokes it directly.
@Riverpod(keepAlive: true)
class ImportedSoundFonts extends _$ImportedSoundFonts {
  /// Preferences key under which the JSON-encoded registry lives.
  static const String prefsKey = 'imported_soundfonts';

  /// Where those of an account are. [prefsKey] alone holds those of nobody: a guest,
  /// or the app from before they were kept by account.
  static String keyOf(String? userId) =>
      userId == null ? prefsKey : '$prefsKey:$userId';

  String? _userId;

  @override
  Future<List<PianoEntry>> build() async {
    ref.watch(musicDataEpochProvider);
    final userId = _userId = ref.watch(currentUserIdProvider);
    // Who is there is not known yet: whoever waits for the sounds waits for the
    // right ones, or a selected import would be taken for a removed one.
    if (userId == null &&
        ref.watch(sessionNotifierProvider.select((s) => s is SessionUnknown))) {
      return Completer<List<PianoEntry>>().future;
    }
    final local = await _loadLocal(userId);
    // Best-effort server sync (change: add-soundfont-moderation): imports are now
    // server-backed and follow the user across devices. Offline / unauthenticated
    // → the local registry stands, and syncs on a later build.
    try {
      return await _sync(local);
    } catch (_) {
      return local;
    }
  }

  /// Re-runs the server sync against the current registry — e.g. when the sound
  /// hub is shown — so a moderation decision made elsewhere (a proposal going
  /// `pending` → `accepted`/`rejected`) is reflected without a relaunch. Keeps the
  /// current data visible (no loading flash) and is best-effort: an offline/error
  /// sync leaves the current state untouched.
  Future<void> refresh() async {
    final current = state.valueOrNull;
    if (current == null) return; // still loading; build() will sync
    final userId = _userId;
    try {
      final synced = await _sync(current);
      if (userId == _userId) state = AsyncData(synced);
    } catch (_) {
      // Keep the current state on a sync failure.
    }
  }

  Future<List<PianoEntry>> _loadLocal(String? userId) async {
    final prefs = ref.read(preferencesServiceProvider);
    try {
      final own = decode(await prefs.getString(keyOf(userId))) ?? const [];
      if (userId == null) return own;
      // Those of nobody belong to whoever signs in.
      final nobodys = decode(await prefs.getString(prefsKey)) ?? const [];
      if (nobodys.isEmpty) return own;
      final held = {for (final e in own) e.id};
      final all = [
        ...own,
        for (final e in nobodys)
          if (!held.contains(e.id)) e,
      ];
      await prefs.setString(keyOf(userId), _encode(all));
      await prefs.remove(prefsKey);
      return all;
    } catch (_) {
      return const []; // storage unavailable / corrupt → empty
    }
  }

  /// Reconciles the local registry with the private server library: migrates any
  /// local-only import up (idempotent by content), then pulls the server library
  /// down, caching each font's bytes to a local file the engine can load.
  Future<List<PianoEntry>> _sync(List<PianoEntry> local) async {
    // Nothing from before an erasure goes up (change: add-music-data-erasure). When
    // this device is emptied on the way, [local] is out of date: the sync gives up,
    // since this provider is already being built again.
    final service = ref.read(privateSoundFontServiceProvider);
    final importer = ref.read(soundFontImporterProvider);
    final epochs = ref.read(musicDataEpochProvider.notifier);
    final epoch = ref.read(musicDataEpochProvider);
    final userId = _userId;
    if (!await ref.read(musicDataErasureProvider.notifier).ensureFresh()) {
      return local;
    }
    if (!epochs.isNow(epoch)) throw const _ErasedMeanwhile();
    final migrated = await _migrateLocalImports(local, service);
    final remoteList = await service.list();
    final result = await _pullServerLibrary(migrated, remoteList, service);
    if (!epochs.isNow(epoch)) {
      for (final entry in result) {
        await importer.deleteImport(entry);
      }
      throw const _ErasedMeanwhile();
    }
    // Someone else is there: the sounds stay with whose they are.
    if (userId != _userId) throw const _ErasedMeanwhile();
    // Only persist when the sync actually changed the registry, so a no-op sync
    // never writes. `result` carries no proposal status, so the comparison stays
    // structural.
    if (!listEquals(local, result)) await _persist(result);
    return _withProposalStatus(result, remoteList);
  }

  /// Upload any local-only import (no server id yet) to the private library. Guards
  /// with a synchronous existence check so a missing file never spawns real file
  /// I/O (which would otherwise leave `build()` pending in a widget test).
  Future<List<PianoEntry>> _migrateLocalImports(
    List<PianoEntry> local,
    PrivateSoundFontService service,
  ) async {
    final migrated = <PianoEntry>[];
    for (final e in local) {
      if (e.remoteId != null || !File(e.source).existsSync()) {
        migrated.add(e);
        continue;
      }
      try {
        final bytes = await File(e.source).readAsBytes();
        final remote = await service.import(bytes, e.label);
        migrated.add(e.copyWith(remoteId: remote.id));
      } catch (_) {
        migrated.add(e); // keep as a local-only import; retries next build
      }
    }
    return migrated;
  }

  /// Add any server font not already held, downloading its bytes to a cache file.
  Future<List<PianoEntry>> _pullServerLibrary(
    List<PianoEntry> migrated,
    List<RemoteSoundFont> remoteList,
    PrivateSoundFontService service,
  ) async {
    final held = {
      for (final e in migrated)
        if (e.remoteId != null) e.remoteId!,
    };
    final toFetch = remoteList.where((r) => !held.contains(r.id)).toList();
    if (toFetch.isEmpty) return migrated;
    // Only resolve the (platform-backed) storage dir when there's a font to cache,
    // so a no-op sync never depends on path_provider.
    final dir = await ref.read(soundFontStorageDirProvider.future);
    final result = <PianoEntry>[...migrated];
    for (final r in toFetch) {
      final entry = await _cacheServerFont(r, dir, service);
      if (entry != null) result.add(entry);
    }
    return result;
  }

  /// Download + cache one server font's bytes to a local file the FFI can load;
  /// `null` when the bytes couldn't be fetched (it stays server-side).
  Future<PianoEntry?> _cacheServerFont(
    RemoteSoundFont r,
    Directory dir,
    PrivateSoundFontService service,
  ) async {
    try {
      final file = File('${dir.path}/remote-${r.id}.sf2');
      if (!file.existsSync()) {
        await file.writeAsBytes(await service.download(r.id), flush: true);
      }
      // The private-library listing does not carry the instrument family (the
      // sync wire is still family-less — see [importSoundFont]), so a font
      // imported on another device is re-detected from the cached bytes'
      // preset banks here, with the same rule the local import uses (change:
      // add-drum-audio-channel).
      SoundFontFamilyEvidence? evidence;
      try {
        evidence = await ref.read(soundFontFamilyProbeProvider)(file.path);
      } catch (_) {
        evidence = null;
      }
      return PianoEntry(
        id: r.id,
        label: r.label,
        kind: PianoKind.user,
        source: file.path,
        family: familyFromEvidence(evidence),
        remoteId: r.id,
      );
    } catch (_) {
      return null;
    }
  }

  /// Attach each font's (server-derived, non-persisted) proposal moderation status
  /// so the UI can show a tag + hide the propose action once submitted. A
  /// `rejected` proposal also carries the moderator's motive (change:
  /// add-soundfont-uploader-attribution); any other status clears a stale one.
  List<PianoEntry> _withProposalStatus(
    List<PianoEntry> result,
    List<RemoteSoundFont> remoteList,
  ) {
    final byRemote = {for (final r in remoteList) r.id: r};
    return [
      for (final e in result)
        (e.remoteId != null && byRemote[e.remoteId]?.proposalStatus != null)
            ? e.copyWith(
                proposalStatus: byRemote[e.remoteId]!.proposalStatus,
                proposalRejectionReason: byRemote[e.remoteId]!.rejectionReason,
              )
            : e,
    ];
  }

  /// Runs the import flow (pick → validate → copy), uploads the font to the
  /// user's private server library so it syncs across devices, and appends it to
  /// the registry. Returns the imported entry, or `null` when the user cancels.
  /// Rethrows [SoundFontImportException] for an invalid file (registry
  /// unchanged). A failed **upload** is non-fatal: the import stays local-only and
  /// syncs on a later build.
  Future<PianoEntry?> importSoundFont() async {
    final entry = await ref.read(soundFontImporterProvider).importSoundFont();
    if (entry == null) return null;
    // Persist the LOCAL entry before awaiting the server upload (change:
    // add-client-transport-deadlines, design D5): the upload is deliberately
    // uncapped (bulk), so a hung transfer never throws — awaited first, it
    // could wedge an import that is documented as unable to fail on it. The
    // sync on a later build reconciles the remoteId if none is won here.
    await _append(entry);
    var synced = entry;
    try {
      // `existsSync` guard: only touch the filesystem for a real copied file, so a
      // fake importer (tests) doesn't spawn real I/O the widget harness can't drain.
      if (File(entry.source).existsSync()) {
        final bytes = await File(entry.source).readAsBytes();
        // The detected family rides the sync as the declared claim — the
        // server VERIFIES it against the bytes' preset banks (a mismatch is
        // refused), where an absent claim would merely be re-detected.
        final remote = await ref
            .read(privateSoundFontServiceProvider)
            .import(bytes, entry.label, family: entry.family.name);
        synced = entry.copyWith(remoteId: remote.id);
        await _replace(entry.id, synced);
      }
    } on PrivateSoundFontException catch (e) {
      // A quota refusal (403) is surfaced as a cue (change:
      // add-premium-subscription); anything else stays a silent local-only import.
      if (e.statusCode == 403) {
        ref.read(libraryQuotaCueProvider.notifier).bump();
      }
    } catch (_) {
      // Offline / server error: keep the local import; it migrates on next sync.
    }
    unawaited(
      ref
          .read(usageTrackingNotifierProvider.notifier)
          .record(UsageActions.soundfontUpload),
    );
    return synced;
  }

  /// Appends [entry] to the registry and persists it.
  Future<void> _append(PianoEntry entry) async {
    final next = <PianoEntry>[...?state.valueOrNull, entry];
    state = AsyncData(next);
    await _persist(next);
  }

  /// Replaces the entry with [id] by [to] and persists the registry.
  Future<void> _replace(String id, PianoEntry to) async {
    final next = <PianoEntry>[
      for (final e in state.valueOrNull ?? const <PianoEntry>[])
        if (e.id == id) to else e,
    ];
    state = AsyncData(next);
    await _persist(next);
  }

  /// Saves a picked `.sf2` under [label] into the private library (copy locally +
  /// upload to the server) and appends it. Used by the dedicated management
  /// screen's add drawer, where the user sets the label before committing. A
  /// failed upload is non-fatal (kept local, syncs later).
  ///
  /// [onAdded] is called once the sound is in the library, before the upload,
  /// which can be long.
  Future<PianoEntry> addImport(
    Uint8List bytes,
    String label, {
    void Function(PianoEntry entry)? onAdded,
  }) async {
    final entry = await ref.read(soundFontImporterProvider).save(bytes, label);
    // Persist local first — same reasoning as [importSoundFont]: the uncapped
    // bulk upload must not be able to wedge the import.
    await _append(entry);
    onAdded?.call(entry);
    var synced = entry;
    try {
      final remote = await ref
          .read(privateSoundFontServiceProvider)
          .import(bytes, entry.label);
      synced = entry.copyWith(remoteId: remote.id);
      await _replace(entry.id, synced);
    } on PrivateSoundFontException catch (e) {
      if (e.statusCode == 403) {
        ref.read(libraryQuotaCueProvider.notifier).bump();
      }
    } catch (_) {
      // Offline / server error: keep the local import; it migrates on next sync.
    }
    return synced;
  }

  /// Renames an imported font. Local-only + persisted: the sync keeps entries it
  /// already holds, so a rename survives re-syncs without a server round-trip.
  Future<void> rename(String id, String label) async {
    final current = state.valueOrNull ?? const <PianoEntry>[];
    final trimmed = label.trim();
    if (trimmed.isEmpty) return;
    final next = <PianoEntry>[
      for (final e in current)
        if (e.id == id) e.copyWith(label: trimmed) else e,
    ];
    state = AsyncData(next);
    await _persist(next);
  }

  /// Proposes an imported font to the public catalog with a mandatory licence
  /// declaration + right-to-distribute [attestation] (change:
  /// add-soundfont-moderation). Re-proposing a **rejected** font carries the
  /// mandatory [resubmissionNote] justification (change:
  /// add-soundfont-uploader-attribution). Throws [PrivateSoundFontException] if
  /// the font has not synced to the server yet or the server refuses the proposal.
  Future<void> proposeToPublicCatalog(
    String id, {
    required String license,
    String attribution = '',
    required bool attestation,
    String? resubmissionNote,
  }) async {
    final current = state.valueOrNull ?? const <PianoEntry>[];
    final matches = current.where((e) => e.id == id);
    if (matches.isEmpty) return;
    final remoteId = matches.first.remoteId;
    if (remoteId == null) {
      throw const PrivateSoundFontException('font not synced yet');
    }
    await ref
        .read(privateSoundFontServiceProvider)
        .propose(
          remoteId,
          license: license,
          attribution: attribution,
          attestation: attestation,
          resubmissionNote: resubmissionNote,
        );
    // Optimistically reflect the pending submission so the UI updates immediately
    // and survives a relaunch (persisted); the next sync upgrades it to
    // accepted/rejected from the server. A re-proposal clears the stale
    // rejection reason (the row reopened server-side).
    final next = <PianoEntry>[
      for (final e in current)
        if (e.id == id)
          e.copyWith(proposalStatus: 'pending', proposalRejectionReason: null)
        else
          e,
    ];
    state = AsyncData(next);
    await _persist(next);
    unawaited(
      ref
          .read(usageTrackingNotifierProvider.notifier)
          .record(UsageActions.soundfontPropose),
    );
  }

  /// Removes an imported piano: deletes its private server copy (so it stops
  /// syncing to other devices), deletes the local cached file, and drops it from
  /// the registry. A no-op for an unknown id. If the removed piano was selected,
  /// the selection notifier (watching the catalog) falls back to the default.
  Future<void> remove(String id) async {
    final current = state.valueOrNull ?? const <PianoEntry>[];
    final matches = current.where((e) => e.id == id);
    if (matches.isEmpty) return;
    final entry = matches.first;
    // Remove server-side first (best-effort) so it doesn't re-sync back.
    final remoteId = entry.remoteId;
    if (remoteId != null) {
      try {
        await ref.read(privateSoundFontServiceProvider).delete(remoteId);
      } catch (_) {
        // Best-effort: a failed server delete must not block local removal.
      }
    }
    await ref.read(soundFontImporterProvider).deleteImport(entry);
    final next = <PianoEntry>[
      for (final e in current)
        if (e.id != id) e,
    ];
    state = AsyncData(next);
    await _persist(next);
  }

  Future<void> _persist(List<PianoEntry> entries) async {
    try {
      await ref
          .read(preferencesServiceProvider)
          .setString(keyOf(_userId), _encode(entries));
    } catch (_) {
      // Best-effort: the in-memory registry still applies this session.
    }
  }

  static String _encode(List<PianoEntry> entries) =>
      jsonEncode([for (final e in entries) e.toJson()]);

  /// The registry as stored under [keyOf]; null when it cannot be read.
  static List<PianoEntry>? decode(String? raw) {
    if (raw == null) return null;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return [
        for (final item in list)
          PianoEntry.fromJson(item as Map<String, dynamic>),
      ].where((e) => e.kind == PianoKind.user).toList();
    } catch (_) {
      return null; // corrupt value → keep defaults
    }
  }
}

/// Transient cue: the private `.sf2` library quota refused an import (HTTP 403,
/// change: add-premium-subscription). A dedicated listener surfaces it once; the
/// import itself stays local-only.
@Riverpod(keepAlive: true)
class LibraryQuotaCue extends _$LibraryQuotaCue {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

/// The device was emptied, or changed hands, while a sync was under way: its result is dropped.
class _ErasedMeanwhile implements Exception {
  const _ErasedMeanwhile();
}
