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
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../analytics/usage_actions.dart';
import '../services/audio_capture_service.dart';
import '../src/rust/api/audio_input.dart' show InputRouteKind;
import '../services/preferences_service.dart';
import 'performance_scoring_core.dart';
import 'selected_audio_input.dart';
import 'usage_tracking_notifier.dart';

part 'input_calibration_notifier.freezed.dart';
part 'input_calibration_notifier.g.dart';

/// Where a calibration attempt stands, for the UI (change:
/// add-acoustic-piano-input). Failure reasons are separate states — each has
/// its own localized guidance, never a raw technical string.
enum CalibrationStatus {
  /// No run in progress.
  idle,

  /// A run is in progress (including a pending permission prompt).
  running,

  /// The last run measured a round trip; it is stored for the active route.
  done,

  /// The last run never heard the reference click — volume, distance, noise.
  notDetected,

  /// The microphone permission is denied; only the system settings help.
  permissionDenied,

  /// The active route is a Bluetooth microphone — refused for acquisition.
  refusedBluetooth,
}

/// The calibration record the UI reads: the active route and its verdict, the
/// per-route stored measurements, and the state of the current attempt.
@freezed
abstract class InputCalibrationState with _$InputCalibrationState {
  const factory InputCalibrationState({
    /// The input capture would use right now (null = none reported yet).
    CaptureRoute? route,

    /// Stored measurements, keyed by route name — a route with no entry has
    /// simply never been calibrated (spec: route change invalidates by
    /// construction, because the new route has no stored value).
    @Default(<String, double>{}) Map<String, double> stored,

    /// The last measure on a device that names no microphone to remember it
    /// by: it holds until the app is closed.
    double? unnamedMs,

    @Default(CalibrationStatus.idle) CalibrationStatus status,

    /// Runtime-only: whether the persisted store has been read back.
    @Default(false) bool hydrated,
  }) = _InputCalibrationState;

  const InputCalibrationState._();

  /// The measured round trip for the active route, or null when uncalibrated.
  double? get measuredMs => route == null ? unnamedMs : stored[route!.name];
}

/// Owns the calibration flow and the per-route measurement store (spec:
/// Measured Input-Offset Calibration). The measurement is closed-loop — the
/// engine emits the click and times its return — so the stored value is always
/// a measured one, never a guess.
@Riverpod(keepAlive: true)
class InputCalibration extends _$InputCalibration {
  static const String prefsKey = 'input_calibration';

  StreamSubscription<CaptureRoute?>? _routeSub;

  /// The attempt whose result still counts. The engine cannot be stopped, so a
  /// cancelled measure ends on its own and its result is dropped.
  int _attempt = 0;

  /// The measure the engine is running, even when nobody waits for it.
  Future<CalibrationMeasurement?>? _measuring;
  Future<void> _restored = Future.value();

  @override
  InputCalibrationState build() {
    final service = ref.watch(audioCaptureServiceProvider);
    _routeSub?.cancel();
    _routeSub = service.routeChanges().listen(_onRouteChanged);
    // A desktop device selection changes what capture would open, and the
    // platform pushes nothing there — react to the selection provider instead
    // (rule: listen and update self, never poke a sibling).
    ref.listen(selectedAudioInputProvider, (_, _) => _refreshRoute());
    ref.onDispose(() {
      _routeSub?.cancel();
      _routeSub = null;
    });
    _restored = Future<void>.microtask(_restore);
    return const InputCalibrationState();
  }

  Future<void> _restore() async {
    var stored = const <String, double>{};
    CaptureRoute? lastRoute;
    try {
      final raw = await ref
          .read(preferencesServiceProvider)
          .getString(prefsKey);
      if (raw != null) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        if (decoded['measurements'] is Map<String, dynamic>) {
          stored = (decoded['measurements'] as Map<String, dynamic>).map(
            (k, v) => MapEntry(k, (v as num).toDouble()),
          );
          final r = decoded['lastRoute'] as Map<String, dynamic>?;
          final name = r?['name'] as String?;
          if (name != null) {
            lastRoute = CaptureRoute(
              name: name,
              kind:
                  InputRouteKind.values.asNameMap()[r?['kind'] as String?] ??
                  InputRouteKind.other,
              refusedBluetooth: false,
            );
          }
        } else {
          // Legacy shape: the bare name→ms map from before the route was
          // persisted alongside.
          stored = decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
        }
      }
    } catch (_) {
      // Storage unavailable / corrupt → no stored measurements.
    }
    CaptureRoute? route;
    try {
      route = await ref.read(audioCaptureServiceProvider).activeRoute();
    } catch (_) {}
    // A mobile playback session reports no input at all: outside a capture
    // session the platform's answer is null even though the microphone is
    // right there. Present the persisted last route rather than nothing.
    state = state.copyWith(
      stored: stored,
      route: route ?? lastRoute,
      hydrated: true,
    );
  }

  Future<void> _refreshRoute() async {
    try {
      _onRouteChanged(
        await ref.read(audioCaptureServiceProvider).activeRoute(),
      );
    } catch (_) {}
  }

  void _onRouteChanged(CaptureRoute? route) {
    // Null is session noise, not a vanished microphone: closing the capture
    // session (mobile flips back to a playback-only session) reports no
    // inputs. Keep presenting the route we know — and its measurement.
    if (route == null && state.route != null) return;
    // The stored map is keyed by route, so switching routes needs no
    // invalidation: the new route reads its own (possibly absent) entry. A
    // standing refusal lifts here too (spec: refusal lifts when the route
    // changes).
    state = state.copyWith(
      route: route,
      status: state.status == CalibrationStatus.refusedBluetooth
          ? CalibrationStatus.idle
          : state.status,
    );
  }

  /// Opens the setup: measures at once when this microphone never was, or when
  /// it cannot be used; otherwise what is known stays on screen.
  Future<void> begin() async {
    if (state.status == CalibrationStatus.running) return;
    state = state.copyWith(status: CalibrationStatus.idle);
    await _restored;
    await _refreshRoute();
    if (state.measuredMs == null || (state.route?.refusedBluetooth ?? false)) {
      await runCalibration();
    }
  }

  /// Gives up the measure in progress. What was measured before stays.
  void cancel() {
    if (state.status != CalibrationStatus.running) return;
    _attempt++;
    state = state.copyWith(status: CalibrationStatus.idle);
  }

  /// Opens this app's page in the system settings.
  void openSystemSettings() =>
      unawaited(ref.read(audioCaptureServiceProvider).openSystemSettings());

  /// The player is back in the app: measures at once if the microphone has been
  /// allowed meanwhile.
  Future<void> resume() async {
    if (state.status != CalibrationStatus.permissionDenied) return;
    final permission = await ref
        .read(audioCaptureServiceProvider)
        .permissionStatus();
    if (permission == InputPermissionStatus.granted) await runCalibration();
  }

  /// Runs one calibration against the active route: permission, verdict,
  /// measurement, persistence — every exit sets a UI-consumable status.
  Future<void> runCalibration() async {
    if (state.status == CalibrationStatus.running) return;
    final service = ref.read(audioCaptureServiceProvider);
    final attempt = ++_attempt;
    state = state.copyWith(status: CalibrationStatus.running);

    var permission = await service.permissionStatus();
    if (permission == InputPermissionStatus.undetermined) {
      permission = await service.requestPermission()
          ? InputPermissionStatus.granted
          : InputPermissionStatus.denied;
    }
    if (attempt != _attempt) return;
    if (permission != InputPermissionStatus.granted) {
      state = state.copyWith(status: CalibrationStatus.permissionDenied);
      _ship('permission_denied');
      return;
    }

    // Outside a capture a phone may report no input: keep the one we know.
    final route = await service.activeRoute() ?? state.route;
    if (attempt != _attempt) return;
    state = state.copyWith(route: route);
    if (route != null && route.refusedBluetooth) {
      state = state.copyWith(status: CalibrationStatus.refusedBluetooth);
      _ship('refused_bluetooth');
      return;
    }

    // One measure at a time: a cancelled one ends before the next begins.
    await _measuring;
    if (attempt != _attempt) return;
    final measurement = await (_measuring = service.runCalibration());
    if (attempt != _attempt) return;
    if (measurement == null) {
      state = state.copyWith(status: CalibrationStatus.notDetected);
      _ship('not_detected');
      return;
    }

    final stored = Map<String, double>.from(state.stored);
    // The capture itself may have named the microphone.
    final measured = route ?? state.route;
    if (measured != null) stored[measured.name] = measurement.latencyMs;
    state = state.copyWith(
      stored: stored,
      unnamedMs: measured == null ? measurement.latencyMs : state.unnamedMs,
      status: CalibrationStatus.done,
    );
    _persist(stored, measured);
    _ship(_latencyBand(measurement.latencyMs));
  }

  Future<void> _persist(Map<String, double> stored, CaptureRoute? route) async {
    try {
      await ref
          .read(preferencesServiceProvider)
          .setString(
            prefsKey,
            jsonEncode({
              'measurements': stored,
              if (route != null)
                'lastRoute': {'name': route.name, 'kind': route.kind.name},
            }),
          );
    } catch (_) {
      // Best-effort: the in-memory value still applies this session.
    }
  }

  /// The D7 fleet probe: ship the outcome as a low-cardinality bucket through
  /// the existing usage path — never the raw measurement.
  void _ship(String bucket) {
    unawaited(
      ref
          .read(usageTrackingNotifierProvider.notifier)
          .record(UsageActions.inputCalibration, variant: bucket),
    );
  }

  static String _latencyBand(double ms) {
    if (ms < 80) return 'lt80';
    if (ms < 160) return 'lt160';
    return 'gte160';
  }
}

/// The free-run availability verdict for the microphone source (spec:
/// Free-Run Gated On Measured Latency).
enum MicFreeRunGate {
  /// The measured chain fits the free-run windows: scored free-run available.
  ok,

  /// No stored measurement for the active route: calibrate first.
  needsCalibration,

  /// The measured chain exceeds what the free-run windows tolerate: honest
  /// devices stay on Wait Mode.
  latencyTooHigh,
}

/// The longest measured delay free play accepts, in milliseconds: beyond it the
/// rhythm would be judged wrongly.
const double kMicFreePlayLimitMs =
    ScoringWindows.freeBindMs - kDetectionConfirmMs;

/// Whether scored free-run play may open with the microphone source: only on
/// a **measured** round trip whose full chain (measurement + the detector's
/// confirmation window) still fits inside the binding window — beyond that,
/// compensating the mean leaves too much spread to bind attacks honestly.
@riverpod
MicFreeRunGate micFreeRunGate(Ref ref) {
  final measured = ref.watch(measuredInputOffsetMsProvider);
  if (measured == null) return MicFreeRunGate.needsCalibration;
  return measured <= kMicFreePlayLimitMs
      ? MicFreeRunGate.ok
      : MicFreeRunGate.latencyTooHigh;
}

/// The measured input offset for the active capture route, in milliseconds —
/// null while uncalibrated. What audio-sourced scoring subtracts (delta spec:
/// Measured Input Offset Applied To Audio-Sourced Attacks) and what the
/// free-run gate compares against the windows.
@riverpod
double? measuredInputOffsetMs(Ref ref) =>
    ref.watch(inputCalibrationProvider.select((s) => s.measuredMs));
