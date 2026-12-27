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
import 'dart:typed_data';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../analytics/usage_actions.dart';
import '../services/auth_service.dart' show AuthError, AuthException;
import '../services/file_picker_service.dart';
import '../services/notation_engine.dart';
import '../services/score_upload_service.dart';
import '../src/rust/api/musicxml.dart' show InstrumentKind, ScoreSummary;
import 'drums_access.dart';
import 'score_catalog.dart' show PracticeLevel;
import 'usage_tracking_notifier.dart';

part 'score_upload_notifier.freezed.dart';
part 'score_upload_notifier.g.dart';

/// Why a submission did not go through. The screen says each one in the player's
/// language; the raw exception is never shown.
enum UploadFailure {
  /// A fact, not a failure (change: add-client-transport-deadlines): after an
  /// abandoned upload that in fact landed, submitting again is the expected
  /// path, and the server dedups on (owner, sha256).
  duplicate,
  limitReached,
  invalid,
  sessionExpired,
  offline,

  /// Drum scores are not open to this caller (change: add-drums-access).
  drumsNotAvailable,
  other;

  static UploadFailure of(Object error) {
    if (error is! AuthException) return other;
    return switch (error.error) {
      AuthError.alreadyExists => duplicate,
      AuthError.rateLimited => limitReached,
      AuthError.invalidArgument => invalid,
      AuthError.unauthenticated => sessionExpired,
      AuthError.unavailable => offline,
      AuthError.permissionDenied
          when (error.message ?? '').startsWith(kDrumsNotAvailableCode) =>
        drumsNotAvailable,
      _ => other,
    };
  }
}

/// Immutable state of the single-score import (change: restyle-music-app): pick a
/// file, then check, declare and add on one page. One value carries the whole flow: the picked file, its client-side validation result, the rights
/// attestation, the chosen difficulty, and the submission status. Mutated only
/// via [ScoreUploadNotifier] (copyWith), never in place.
@freezed
abstract class ScoreUploadState with _$ScoreUploadState {
  const ScoreUploadState._();

  const factory ScoreUploadState({
    PickedScoreFile? file,
    @Default(false) bool validating,

    /// Server-parity summary of the validated file (metadata shown read-only).
    ScoreSummary? summary,

    /// Typed reject code when validation failed (`too_large`/`undecodable`/…).
    String? rejectCode,

    /// The rights attestation (design 2b).
    RightsBasis? rightsBasis,
    @Default(false) bool rightsAck,

    /// Fallback title/composer the user may type when the file carries none
    /// (server uses them only then; a parsed value always wins).
    String? fallbackTitle,
    String? fallbackComposer,

    /// The chosen difficulty.
    PracticeLevel? level,
    @Default(false) bool submitting,

    /// Set on a successful upload.
    ContributedScore? result,

    /// Why the last submission failed (inputs are kept, so it can be retried).
    UploadFailure? failure,

    /// A multi-file selection awaiting the batch flow (change:
    /// add-private-score-catalog). Non-empty is the SIGNAL that the user picked
    /// several files: a listener widget hands them to the batch notifier and
    /// navigates. The wizard itself never processes them.
    @Default(<PickedScoreFile>[]) List<PickedScoreFile> batchSelection,
  }) = _ScoreUploadState;

  /// A file passed client-side validation (has a summary, no reject).
  bool get isValidated => summary != null && rejectCode == null;

  /// The rights attestation is complete (basis chosen + checkbox ticked).
  bool get hasAttestation => rightsBasis != null && rightsAck;

  /// The score already carries a title, or the user supplied a fallback one.
  /// A title is mandatory (the server rejects an untitled upload).
  bool get hasTitle =>
      (summary?.title?.isNotEmpty ?? false) ||
      (fallbackTitle?.trim().isNotEmpty ?? false);

  /// The title is what is left to give: everything else is declared, or the one
  /// that was typed has been erased. An untouched page is not reproached with it.
  bool get titleMissing =>
      isValidated &&
      !hasTitle &&
      (fallbackTitle != null || (level != null && hasAttestation));

  /// Everything the server needs is there: a validated and titled score, a
  /// level, and the mandatory rights attestation.
  bool get canSubmit =>
      isValidated && hasTitle && level != null && hasAttestation && !submitting;

  /// The flow completed successfully.
  bool get isDone => result != null;
}

/// Drives the single-score import
/// (`pick → validating → refused or checking → submitting → done/failed`),
/// depending on the injectable picker / notation-engine / upload-service seams so
/// it is fully testable without the native library or a live backend.
@riverpod
class ScoreUploadNotifier extends _$ScoreUploadNotifier {
  /// Set when the user leaves the upload flow (the provider is autoDispose).
  /// Post-`await` state writes in [submit] check it so an abandoned upload's
  /// late result is discarded **explicitly** — under Riverpod 2.6.1 a write to
  /// a disposed notifier happens to be dropped silently, but that is an
  /// implementation detail (3.x throws), not a contract. `Ref.mounted` does
  /// not exist on this major. Abandoning claims nothing: no "cancelled", no
  /// "sent" — the request may already have been applied server-side, and
  /// `MyUploads` reports the truth on its next refresh (design D11).
  var _disposed = false;

  @override
  ScoreUploadState build() {
    ref.onDispose(() => _disposed = true);
    return const ScoreUploadState();
  }

  /// Pick one **or several** files (change: add-private-score-catalog). One file
  /// runs the wizard exactly as before; several route to the batch flow by
  /// publishing them in [ScoreUploadState.batchSelection] — the navigation itself
  /// is a listener's job, not this notifier's.
  Future<void> pickForImport() async =>
      _import(await ref.read(filePickerProvider).pickScores());

  /// Same as [pickForImport] for files dropped on the page of a computer. A file
  /// that cannot be read counts as an empty one, which is then refused with its
  /// reason: ignoring it would look like nothing happened.
  Future<void> importDropped(List<DroppedFile> files) async => _import([
    for (final file in files)
      PickedScoreFile(
        name: file.name,
        bytes: await file.read().catchError((Object _) => Uint8List(0)),
      ),
  ]);

  Future<void> _import(List<PickedScoreFile> picked) async {
    if (picked.isEmpty || _disposed || state.validating) return;
    if (picked.length == 1) {
      await _validate(picked.first);
      return;
    }
    state = state.copyWith(batchSelection: List.unmodifiable(picked));
  }

  /// Clear the batch signal once a listener has acted on it, so returning to the
  /// wizard does not navigate again.
  void clearBatchSelection() =>
      state = state.copyWith(batchSelection: const []);

  /// Pick a file and validate it locally. A cancelled pick is a no-op.
  Future<void> pickAndValidate() async {
    final picked = await ref.read(filePickerProvider).pickScore();
    if (picked == null) return;
    await _validate(picked);
  }

  /// Validate one picked file and seat it in the wizard.
  Future<void> _validate(PickedScoreFile picked) async {
    // Start over: nothing declared about another file carries over.
    state = ScoreUploadState(file: picked, validating: true);
    final outcome = await ref
        .read(notationEngineProvider)
        .validate(picked.bytes);
    if (_disposed) return;
    var rejectCode = outcome.rejectCode;
    // Drum gate (change: add-drums-access): a percussion score is valid, but
    // uploading one requires the drum feature — refuse locally, like any other
    // validation refusal, when it is not visible to this caller. The backend
    // refuses the same upload independently (defence in depth).
    if (rejectCode == null &&
        outcome.summary?.instrument == InstrumentKind.percussion &&
        !ref.read(drumsEnabledProvider)) {
      rejectCode = kDrumsNotAvailableCode;
    }
    state = state.copyWith(
      validating: false,
      summary: outcome.summary,
      rejectCode: rejectCode,
    );
  }

  /// Set the declared rights basis (author / public domain).
  void setRightsBasis(RightsBasis basis) =>
      state = state.copyWith(rightsBasis: basis);

  /// Toggle the authorship/rights confirmation checkbox.
  void setRightsAck(bool ack) => state = state.copyWith(rightsAck: ack);

  /// Choose the difficulty.
  void setLevel(PracticeLevel level) => state = state.copyWith(level: level);

  /// Set the fallback title/composer (only meaningful when the file has none).
  void setFallbackTitle(String v) => state = state.copyWith(fallbackTitle: v);
  void setFallbackComposer(String v) =>
      state = state.copyWith(fallbackComposer: v);

  /// Submit the file bytes + level + rights attestation to the backend. Gated on
  /// [ScoreUploadState.canSubmit]; keeps the user's inputs on a recoverable error
  /// so they can retry.
  Future<void> submit() async {
    if (!state.canSubmit) return;
    final file = state.file!;
    state = state.copyWith(submitting: true, failure: null);
    try {
      final record = await ref
          .read(scoreUploadServiceProvider)
          .upload(
            data: file.bytes,
            filename: file.name,
            level: state.level!,
            rightsBasis: state.rightsBasis!,
            rightsAck: true,
            fallbackTitle: state.fallbackTitle,
            fallbackComposer: state.fallbackComposer,
          );
      if (_disposed) return; // Abandoned: discard the late result, say nothing.
      // Setting `result` is the signal: `MyUploads` listens for this transition
      // and refreshes itself (which cascades to myContributedScores +
      // favoriteScores). The uploader does NOT invalidate a sibling provider.
      state = state.copyWith(submitting: false, result: record);
      // Usage telemetry (change: add-feature-usage-analytics).
      unawaited(
        ref
            .read(usageTrackingNotifierProvider.notifier)
            .record(UsageActions.scoreUpload, subjectId: record.id),
      );
    } catch (e) {
      if (_disposed) return; // Abandoned: a late failure is nobody's news.
      state = state.copyWith(submitting: false, failure: UploadFailure.of(e));
    }
  }

  /// Back to the first step, to pick another file: nothing declared about this one
  /// carries over.
  void reset() => state = const ScoreUploadState();
}
