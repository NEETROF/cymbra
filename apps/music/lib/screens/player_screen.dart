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
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/drum_cascade_painter.dart';
import '../painters/drum_highway_painter.dart';
import '../painters/drum_kit_art.dart';
import '../painters/notation_palette.dart';
import '../painters/partition_painter.dart';
import '../painters/piano_keyboard_painter.dart';
import '../painters/piano_layout.dart';
import '../painters/staff_painter.dart';
import '../painters/synthesia_painter.dart';
import '../src/rust/api/musicxml.dart' show System;
import '../state/drum_kit.dart';
import '../state/notation_data.dart';
import '../state/notation_notifier.dart';
import '../state/run_review.dart';
import '../state/score_catalog.dart';
import '../state/performance_scoring.dart';
import '../state/play_sync_notifier.dart';
import '../state/player_data.dart';
import '../state/player_notifier.dart';
import '../state/player_preferences.dart';
import '../state/session_summary.dart';
import '../state/session_summary_store.dart';
import '../theme/cymbra_theme.dart';
import '../theme/play_palette.dart';
import '../state/coaching_notifier.dart';
import '../widgets/keep_screen_awake.dart';
import '../widgets/kit_piece_labels.dart';
import '../widgets/coach_mark.dart';
import '../widgets/countdown_overlay.dart';
import '../widgets/mic_free_run_listener.dart';
import '../widgets/notation_help_area.dart';
import '../widgets/play_reward_listeners.dart';
import '../widgets/player_bar.dart';
import '../widgets/player_measures.dart';
import '../widgets/hand_chips.dart';
import '../widgets/live_score.dart';
import '../state/measure_notes.dart';
import '../state/note_label.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/player_opening.dart';
import '../widgets/score_font_listener.dart';
import '../widgets/reading_aid.dart';
import '../widgets/scoring_overlay.dart';
import '../widgets/session_summary_modal.dart';
import 'score_load_message.dart';

/// Main screen of the Cymbra player: top bar, rendering area
/// (Synthesia or Staff), keyboard, and transport bar.
/// The pointer surface a percussion score is struck on — the drawn kit. One
/// constant because three surfaces mount it (the two play modes and the
/// staff), and a typo in one of them would silently stop being findable.
const Key kDrumKitSurfaceKey = Key('drum-kit-surface');

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with TickerProviderStateMixin {
  final FocusNode _focusNode = FocusNode();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  /// Breathing cycle of the expected-key highlight while Wait Mode holds
  /// playback — the non-intrusive wait indicator (no banner over the play
  /// surface). Runs only while the gate is blocked.
  late final AnimationController _waitPulse;

  /// Active on-screen-keyboard pointers → the pitch each is holding, so a finger
  /// release note-offs only its own pitch (independent multi-touch). Same-pitch
  /// from multiple sources is last-release-wins: releasing one source clears the
  /// shared [PlayerData.activeNotes] entry even if another still holds it — an
  /// accepted v1 simplification (chords use distinct pitches).
  final Map<int, int> _keyboardPointers = {};

  /// Active pad-strip pointers → the General MIDI number each struck (change:
  /// add-drum-input-mapping), so a finger lifting releases only its own
  /// stroke. Deliberately **no** retrigger exclusivity: a second pointer-down
  /// on a pad another finger still rests on is a fresh stroke, because
  /// alternating two fingers on one pad is how a roll is played (and a
  /// one-shot has no sustained voice an extra attack could steal).
  final Map<int, int> _padPointers = {};

  /// Repaint clock for the pad strip's struck flash. The flash decays on its
  /// own short duration, so it has to animate while playback is **stopped**,
  /// where no playhead frame rebuilds anything. `forward(from: 0)` on each
  /// stroke means the clock runs for exactly one flash and then stops itself.
  ///
  /// Built eagerly here, like [_waitPulse] — never lazily on first percussion
  /// build — so `dispose` always has a controller to dispose.
  late final AnimationController _padFlash;

  /// Keyboard height is derived from the available render height (not fixed) so
  /// it shrinks on short phone-landscape viewports and stays proportionate on
  /// larger screens. Tablet/desktop keep the prior band ([_maxKeyboardHeight]
  /// == the old fixed 150 px, so those layouts don't regress). Phones use a
  /// shorter band so the thin 88-key keyboard doesn't dominate the short
  /// landscape viewport and more height goes to the render area (waterfall /
  /// notation). The floor keeps the keys tappable.
  static const double _minKeyboardHeight = 96;
  static const double _maxKeyboardHeight = 168;
  static const double _keyboardHeightFraction = 0.34;
  static const double _minKeyboardHeightPhone = 78;
  static const double _maxKeyboardHeightPhone = 111;
  static const double _keyboardHeightFractionPhone = 0.28;

  /// Keyboard height for a render column of [availableHeight] pixels (the
  /// [LayoutBuilder] constraints below the top bar). The render area above the
  /// keyboard takes the remainder via [Expanded], staying > 0 as long as the
  /// viewport exceeds the (phone or default) floor.
  double _keyboardHeightFor(double availableHeight, {required bool isPhone}) {
    final fraction = isPhone
        ? _keyboardHeightFractionPhone
        : _keyboardHeightFraction;
    // On a viewport too short for the fixed floor (a shrunken desktop window),
    // the floor yields proportionally so the notation above always keeps the
    // large majority of the height — a dominant keyboard over a crushed staff
    // is worse than small keys.
    final min = math.min(
      isPhone ? _minKeyboardHeightPhone : _minKeyboardHeight,
      availableHeight * 0.20,
    );
    final max = isPhone ? _maxKeyboardHeightPhone : _maxKeyboardHeight;
    return (availableHeight * fraction).clamp(min, max);
  }

  /// A percussion score's drawn kit takes a taller band than the keyboard it
  /// replaces, in the notation modes that show one. The keyboard's height is
  /// sized for a strip of thin keys; a kit is a picture — cymbals above,
  /// drums below, a bass drum under them, each with its name — and squeezed
  /// into the keyboard's band it reads as a row of tokens rather than as an
  /// instrument. The play surfaces already give it a third of their height;
  /// the staff, which needs far less room than a keyboard score's does, can
  /// afford the same.
  static const double _kitBandFraction = 0.42;
  static const double _kitBandFractionPhone = 0.34;
  static const double _maxKitBandHeight = 280;
  static const double _maxKitBandHeightPhone = 170;

  double _kitBandHeightFor(double availableHeight, {required bool isPhone}) {
    final fraction = isPhone ? _kitBandFractionPhone : _kitBandFraction;
    final min = math.min(
      isPhone ? _minKeyboardHeightPhone : _minKeyboardHeight,
      availableHeight * 0.20,
    );
    final max = isPhone ? _maxKitBandHeightPhone : _maxKitBandHeight;
    return (availableHeight * fraction).clamp(min, max);
  }

  /// Random source for the near-miss assist keys (q/s).
  final math.Random _rng = math.Random();

  /// Assist keys → the pitches each fired on key-down, so key-up note-offs
  /// exactly those (a near-miss picks a fresh random pitch each press).
  final Map<LogicalKeyboardKey, Set<int>> _assistPressed = {};

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    _waitPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _padFlash = AnimationController(vsync: this, duration: kStruckFlash);
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1000.0; // ms
    _lastTick = elapsed;
    if (dt > 0 && dt < 100) {
      // Real frame time: the notifier applies the transport speed itself, so the
      // pre-start countdown keeps ticking in wall-clock seconds at any tempo.
      ref.read(playerProvider.notifier).advance(dt);
    }
  }

  /// Desktop keyboard = four practice-assist keys (AZERTY 2×2 cluster):
  ///   a = left-hand correct,  z = right-hand correct,
  ///   q = left-hand near-miss, s = right-hand near-miss.
  /// The correct keys play all notes expected for that hand at the playhead
  /// (satisfying Wait Mode); the near-miss keys play a random nearby wrong note.
  /// Exact, arbitrary notes are played with the on-screen keyboard instead.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final bool rightHand;
    final bool nearMiss;
    if (key == LogicalKeyboardKey.keyA) {
      rightHand = false;
      nearMiss = false;
    } else if (key == LogicalKeyboardKey.keyZ) {
      rightHand = true;
      nearMiss = false;
    } else if (key == LogicalKeyboardKey.keyQ) {
      rightHand = false;
      nearMiss = true;
    } else if (key == LogicalKeyboardKey.keyS) {
      rightHand = true;
      nearMiss = true;
    } else {
      return KeyEventResult.ignored;
    }

    final notifier = ref.read(playerProvider.notifier);
    if (event is KeyDownEvent) {
      if (_assistPressed.containsKey(key)) {
        return KeyEventResult.handled; // already held; ignore stray repeat
      }
      final pitches = _assistPitches(rightHand: rightHand, nearMiss: nearMiss);
      if (pitches.isEmpty) return KeyEventResult.handled;
      _assistPressed[key] = pitches;
      for (final p in pitches) {
        notifier.noteOn(p, source: NoteSource.computerKeyboard);
      }
      return KeyEventResult.handled;
    } else if (event is KeyUpEvent) {
      final pitches = _assistPressed.remove(key);
      if (pitches != null) {
        for (final p in pitches) {
          notifier.noteOff(p, source: NoteSource.computerKeyboard);
        }
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored; // ignore repeats
  }

  /// Pitches an assist key should sound now: the expected notes for [rightHand],
  /// or — for a [nearMiss] — a single random pitch near one of them that never
  /// equals an expected note. Empty when nothing is expected for that hand.
  Set<int> _assistPitches({required bool rightHand, required bool nearMiss}) {
    final data = ref.read(playerProvider);
    // Still not offered on a percussion score. The percussion gate exists now
    // (change: add-drum-scoring), but these four keys are keyed to the
    // STAFF-based hand split, and a drum part is one staff: `a` and `z` would
    // both fire the whole kit at every onset — a one-key auto-play, not a
    // practice assist. The pad strip is the drum score's on-screen controller,
    // and it aims.
    if (data.isPercussion) return const {};
    final expected = data.expectedNotesForHand(
      data.armed ? data.openingOnsetMs ?? data.elapsedMs : data.elapsedMs,
      rightHand: rightHand,
    );
    if (expected.isEmpty) return const {};
    if (!nearMiss) return expected;
    final bounds = data.keyboardBounds;
    return {
      nearMissPitch(
        expected.first,
        lowBound: bounds.low,
        highBound: bounds.high,
        avoid: expected,
        nextRandom: _rng.nextInt,
      ),
    };
  }

  // --- On-screen keyboard (mouse / touch) -------------------------------
  // Routes pointer presses through the same note-on/off path as MIDI and the
  // computer keyboard, so on-screen play drives feedback and the Wait Mode gate
  // identically. Works during playback and when stopped.

  void _onKeyboardPointerDown(
    PointerDownEvent event,
    PianoLayout layout,
    double keyboardHeight,
  ) {
    final pitch = layout.pitchAt(event.localPosition, keyboardHeight);
    if (pitch == null) return;
    _keyboardPointers[event.pointer] = pitch;
    ref
        .read(playerProvider.notifier)
        .noteOn(pitch, source: NoteSource.onScreen);
  }

  void _onKeyboardPointerUp(PointerEvent event) {
    final pitch = _keyboardPointers.remove(event.pointer);
    if (pitch == null) return;
    ref
        .read(playerProvider.notifier)
        .noteOff(pitch, source: NoteSource.onScreen);
  }

  // --- The drawn kit (mouse / touch) ------------------------------------
  // The percussion controller, through the very same note-on/off path (change:
  // add-drum-input-mapping): a pointer-down strikes the piece (or the pedal)
  // under it and emits its General MIDI number, so a stroke drives sounding
  // and feedback exactly like a key press — during playback and while stopped.

  /// EXPERIMENT (drum-highway): the same strike, aimed at the DRAWN kit
  /// instead of the strip of rectangles — the hit areas come from the very
  /// object that painted the drums, so what is struck is what is seen.
  void _onKitPointerDown(
    PointerDownEvent event,
    PlayerData data,
    DrumKitArt art,
  ) {
    final surface = art.hitTest(event.localPosition);
    if (surface == null) return;
    final gm = data.emissionGmForSurface(surface);
    if (gm == null) return;
    _padPointers[event.pointer] = gm;
    ref.read(playerProvider.notifier).noteOn(gm, source: NoteSource.onScreen);
  }

  void _onPadPointerUp(PointerEvent event) {
    final gm = _padPointers.remove(event.pointer);
    if (gm == null) return;
    ref.read(playerProvider.notifier).noteOff(gm, source: NoteSource.onScreen);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusNode.dispose();
    _waitPulse.dispose();
    _padFlash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A scored run just finished: persist the summary and show the modal.
    ref.listen(performanceScorerProvider.select((s) => s.lastResult), (
      prev,
      next,
    ) {
      if (next != null && !identical(next, prev)) {
        _onScoredRunFinished(next);
      }
    });
    // Breathe the expected-key highlight only while a note is awaited with
    // the playhead still; back to the steady highlight the moment it releases.
    ref.listen(playerProvider.select((d) => d.awaitsNote), (_, waiting) {
      if (waiting) {
        _waitPulse.repeat();
      } else {
        _waitPulse
          ..stop()
          ..value = 0;
      }
    });
    // Restart the pad strip's repaint clock on every stroke, whatever its
    // source (change: add-drum-input-mapping), so the struck flash decays
    // smoothly even while playback is stopped — no playhead frame drives it
    // there. Fires on a new struck table, which only a resolved stroke builds.
    ref.listen(playerProvider.select((d) => d.struckSurfacesMs), (_, _) {
      _padFlash.forward(from: 0);
    });
    // The play surface par excellence: the player reads it with both hands on
    // the instrument, so the OS sees no touches and would dim mid-piece — and
    // Wait Mode makes it worse by holding the playhead exactly while the player
    // is stuck (change: keep-play-surfaces-awake).
    return KeepScreenAwake(
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        // Dedicated listener widgets rather than more `ref.listen` in this
        // build method (architecture rule 4): the font-follows-score
        // reaction (change: add-drum-audio-channel — a percussion score
        // installs the remembered kit, leaving restores the piano) and the
        // play-reward level celebration (change: add-play-rewards).
        child: ScoreFontListener(
          percussion: ref.watch(
            playerProvider.select((PlayerData d) => d.isPercussion),
          ),
          child: MicFreeRunListener(
            child: PlayRewardListeners(
              child: PlayerOpeningListener(
                child: RedesignTheme(child: Builder(builder: _buildPlayer)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlayer(BuildContext context) {
    return Scaffold(
      // On a phone the bottom safe-area inset (home-indicator zone) wastes
      // scarce landscape height below the transport bar, so we let the bar
      // extend into it (its own small margin keeps a hair of clearance, and
      // the centred controls sit clear of the thin indicator). Tablet/desktop
      // keep the full safe area.
      body: Stack(
        children: [
          SafeArea(
            bottom: !context.isPhoneLayout,
            child: Builder(
              builder: (context) {
                final Widget renderArea = Consumer(
                  builder: (context, ref, child) {
                    final data = ref.watch(playerProvider);
                    // Load state of the selected score, surfaced in every
                    // render mode (not just Partition): a fetch in flight
                    // shows a spinner, a failure shows an error banner.
                    final notation = ref.watch(notationProvider);
                    final hasSelection =
                        ref.watch(selectedScoreProvider) != null;
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final bounds = data.keyboardBounds;
                        final layout = PianoLayout(
                          width: constraints.maxWidth,
                          lowPitch: bounds.low,
                          highPitch: bounds.high,
                        );
                        final keyboardHeight = _keyboardHeightFor(
                          constraints.maxHeight,
                          isPhone: context.isPhoneLayout,
                        );
                        final kitBandHeight = _kitBandHeightFor(
                          constraints.maxHeight,
                          isPhone: context.isPhoneLayout,
                        );
                        // Synthesia always shows the keyboard (its cascade
                        // aligns to the keys); the Portée honours the user's
                        // hide-keyboard setting; the engraved Partition never
                        // shows it — the notation's own expected-note emphasis
                        // already says what to play, and the freed height is
                        // what keeps the current + next lines on screen.
                        final showKeyboard =
                            data.mode == RenderMode.synthesia ||
                            (data.mode == RenderMode.staff &&
                                data.keyboardVisible);
                        // Reading aid: the awaited notes' names ride on their
                        // own keys, so the aid takes no screen space of its own.
                        final naming = namingConventionOf(context);
                        final aid = readingAidViewOf(
                          data,
                          solfege: naming.solfege,
                          frenchRe: naming.frenchRe,
                        );
                        return Column(
                          children: [
                            // Clip the render area so a painter (e.g. high notes /
                            // beams in Staff mode) never draws over the top bar or
                            // the keyboard below.
                            Expanded(
                              child: Stack(
                                children: [
                                  ClipRect(
                                    key: const Key('render-area'),
                                    child: _buildRenderArea(
                                      context,
                                      layout,
                                      data,
                                      notation,
                                      hasSelection: hasSelection,
                                      isPhone: context.isPhoneLayout,
                                    ),
                                  ),
                                  // The rhythm card floats over the bottom of
                                  // the score, only while the gate holds — so
                                  // it costs the render area no height at all.
                                  const ReadingAidOverlay(),
                                  const Positioned.fill(
                                    child: PlayerOpeningOverlay(),
                                  ),
                                ],
                              ),
                            ),
                            // EXPERIMENT (drum-highway): the strip of
                            // labelled rectangles is gone everywhere. The two
                            // play surfaces DRAW the kit inside themselves;
                            // the staff — which engraves notes but offers
                            // nothing to aim at — gets the SAME drawn kit
                            // under it, so one score never teaches two
                            // pictures of the same instrument.
                            if (data.isPercussion &&
                                data.mode == RenderMode.staff)
                              SizedBox(
                                height: kitBandHeight,
                                child: Builder(
                                  builder: (context) {
                                    DrumKitPainter kit(double nowMs) =>
                                        DrumKitPainter(
                                          palette: PlayPalette.of(context),
                                          lanes: data.presentedDrumLanes,
                                          hasKick: data.hasKickPedal,
                                          struckMs: data.struckSurfacesMs,
                                          nowMs: nowMs,
                                          expectedSurfaces:
                                              data.expectedDrumSurfaces,
                                          playable: data.playableDrumSurfaces,
                                          waitPulse: data.awaitsNote
                                              ? 0.5 -
                                                    0.5 *
                                                        math.cos(
                                                          2 *
                                                              math.pi *
                                                              _waitPulse.value,
                                                        )
                                              : 0,
                                          labels: [
                                            for (final lane
                                                in data.presentedDrumLanes)
                                              kitPieceLabel(
                                                AppLocalizations.of(context),
                                                lane,
                                              ),
                                          ],
                                          kickLabel: AppLocalizations.of(
                                            context,
                                          ).kitPieceKick,
                                          labelStyle: const TextStyle(
                                            fontSize: 13,
                                          ),
                                        );
                                    final size = Size(
                                      constraints.maxWidth,
                                      kitBandHeight,
                                    );
                                    return Listener(
                                      key: kDrumKitSurfaceKey,
                                      onPointerDown: (e) => _onKitPointerDown(
                                        e,
                                        data,
                                        kit(0).artFor(size),
                                      ),
                                      onPointerUp: _onPadPointerUp,
                                      onPointerCancel: _onPadPointerUp,
                                      // Two clocks of its own, both
                                      // independent of the playhead: the
                                      // struck flash's decay and the expected
                                      // pieces' breathing while the gate
                                      // holds. Isolate those frames.
                                      child: RepaintBoundary(
                                        child: AnimatedBuilder(
                                          animation: Listenable.merge([
                                            _padFlash,
                                            _waitPulse,
                                          ]),
                                          builder: (context, _) => CustomPaint(
                                            key: const Key('drum-kit'),
                                            size: size,
                                            painter: kit(
                                              DateTime.now()
                                                  .millisecondsSinceEpoch
                                                  .toDouble(),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              )
                            // Every other percussion mode draws its own kit
                            // (or, on the Partition, deliberately draws none:
                            // a printed page is read, not aimed at) — and must
                            // never fall through to the piano keyboard below.
                            else if (data.isPercussion)
                              const SizedBox.shrink()
                            else if (showKeyboard)
                              SizedBox(
                                height: keyboardHeight,
                                child: Listener(
                                  key: const Key('onscreen-keyboard'),
                                  onPointerDown: (e) => _onKeyboardPointerDown(
                                    e,
                                    layout,
                                    keyboardHeight,
                                  ),
                                  onPointerUp: _onKeyboardPointerUp,
                                  onPointerCancel: _onKeyboardPointerUp,
                                  // Rebuilds each pulse frame only while the
                                  // Wait Mode gate is blocked (the controller
                                  // is stopped otherwise).
                                  child: AnimatedBuilder(
                                    animation: _waitPulse,
                                    builder: (context, _) => CustomPaint(
                                      size: Size(
                                        constraints.maxWidth,
                                        keyboardHeight,
                                      ),
                                      painter: PianoKeyboardPainter(
                                        palette: PlayPalette.of(context),
                                        layout: layout,
                                        activeNotes: data.activeNotes,
                                        requiredNotes: data.expectedKeys,
                                        crafted: true,
                                        compact: context.isPhoneLayout,
                                        usedRange: pitchesUsed(data.notes),
                                        leftHandNotes: data.expectedKeysForHand(
                                          rightHand: false,
                                        ),
                                        chosenWindow: data.keyboardChosenWindow,
                                        noteLabels: aid.names,
                                        solfege: naming.solfege,
                                        frenchRe: naming.frenchRe,
                                        labelFontFamily: DefaultTextStyle.of(
                                          context,
                                        ).style.fontFamily,
                                        // 0→1→0 breathing over each cycle.
                                        waitPulse:
                                            0.5 -
                                            0.5 *
                                                math.cos(
                                                  2 *
                                                      math.pi *
                                                      _waitPulse.value,
                                                ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                );
                return Column(
                  children: [
                    const PlayerBar(),
                    const PlayerMeasures(),
                    SizedBox(height: context.isPhoneLayout ? 4 : 8),
                    Expanded(child: renderArea),
                  ],
                );
              },
            ),
          ),
          // Race-game style get-ready countdown, centred over everything.
          const Positioned.fill(child: CountdownOverlay()),
        ],
      ),
    );
  }

  /// Persists the finished run and presents the summary modal, then clears the
  /// result and applies the player's chosen action.
  Future<void> _onScoredRunFinished(SessionResult result) async {
    await ref.read(sessionSummaryStoreProvider).save(result);
    final sync = ref.read(playSyncNotifierProvider.notifier);
    if (ref.read(playerProvider).isFocusRestrictedRun) {
      // A run with pieces muted is scored and shown, but never submitted
      // (change: add-practice-focus-controls, design D7): a clean groove with
      // the crashes muted is not the same achievement as a clean groove, and
      // the boards carry the same piece id either way. It IS captured as
      // practice, so isolating part of a groove never costs the player their
      // streak — the failure the tester who asked for this control had already
      // hit from the other direction.
      unawaited(
        sync.capturePractice(scoreId: result.pieceId).catchError((Object _) {}),
      );
    } else {
      // Capture the session into the durable play-activity outbox (change: add-play-
      // activity-profile) — before any network attempt, so the stat is never lost;
      // the sender delivers it reliably (retry-until-acked). A no-op for guests.
      unawaited(sync.captureSession(result));
    }
    // Capture the score context now — the piece is unchanged after the run.
    final score = ReplayScore.fromPlayer(ref.read(playerProvider));
    if (!mounted) return;
    final outcome = await showSessionSummary(
      context,
      result,
      score: score,
      wholePiece: !ref.read(playerProvider).isFocusRestrictedRun,
    );
    if (!mounted) return;
    ref.read(performanceScorerProvider.notifier).clearLastResult();
    final player = ref.read(playerProvider.notifier);
    switch (outcome) {
      case (action: SummaryAction.practise, passage: final passage?):
        // Written measures, with the hands and kit pieces of the run.
        player
          ..setPracticeRange(passage.first, passage.last)
          ..arm();
      case (action: SummaryAction.retryAtFullSpeed, passage: _):
        player
          ..setSpeed(1)
          ..restartFromTop();
      case (action: SummaryAction.retry, passage: _):
        // Back to the top, waiting for the first note.
        player.restartFromTop();
      default:
        // Quit: leave play mode and return to the previous screen (library).
        unawaited(Navigator.of(context).maybePop());
    }
  }

  /// The score over the notes. A phone has no room there: it is in the bar.
  static const Widget _surfaceScore = Positioned(
    left: 28,
    top: 9,
    child: LiveScore(size: LiveScoreSize.surface),
  );

  Widget _buildRenderArea(
    BuildContext context,
    PianoLayout layout,
    PlayerData data,
    NotationData notation, {
    required bool hasSelection,
    required bool isPhone,
  }) {
    // The engraved two-stave Partition view needs vertical room the short phone
    // landscape viewport doesn't have (it's unreadable there), so it's
    // unavailable on phones and falls back to the staff view. The mode toggle
    // also hides the Partition segment on phones, so this is only reached if the
    // mode was set on a larger screen before switching to a phone layout.
    // EXPERIMENT (drum-highway): the perspective reading of the same cascade —
    // percussion only, and never a fallback: an unavailable stage falls back to
    // the flat cascade below rather than drawing 88 keyboard lanes into a
    // vanishing point.
    if (data.isPercussion && data.mode == RenderMode.stage) {
      final l10n = AppLocalizations.of(context);
      DrumHighwayPainter stage(double nowMs) => DrumHighwayPainter(
        palette: PlayPalette.of(context),
        lanes: data.presentedDrumLanes,
        notes: data.visibleNotes,
        multiVoice: spansMultipleVoices(data.notes),
        elapsedMs: data.referenceMs,
        struckMs: data.struckSurfacesMs,
        nowMs: nowMs,
        laneLabels: [
          for (final lane in data.presentedDrumLanes) kitPieceLabel(l10n, lane),
        ],
        kickLabel: l10n.kitPieceKick,
        labelStyle: const TextStyle(fontSize: 13),
        expectedSurfaces: data.expectedDrumSurfaces,
        waitPulse: data.awaitsNote ? _waitPulse.value : 0,
        hasKick: data.hasKickPedal,
        measureStartMs: data.measureStartMs,
        writtenMeasureOf: data.writtenMeasureOf,
        speed: data.speed,
        playableSurfaces: data.playableDrumSurfaces,
        beatsMs: data.tempo.beatsMs,
      );
      return Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, c) {
                final size = Size(c.maxWidth, c.maxHeight);
                return Listener(
                  key: kDrumKitSurfaceKey,
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) =>
                      _onKitPointerDown(e, data, stage(0).kitArtFor(size)),
                  onPointerUp: _onPadPointerUp,
                  onPointerCancel: _onPadPointerUp,
                  // The kit lives here now, so its clocks do too: the struck
                  // flash decays and the awaited pieces breathe even while
                  // playback is stopped, which no playhead frame would drive.
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_padFlash, _waitPulse]),
                    // The painter is rebuilt HERE, not captured from the
                    // enclosing build: it carries a wall-clock stamp, and a
                    // painter created once would freeze the flash's decay at
                    // whatever instant the surface last laid out.
                    builder: (context, _) => CustomPaint(
                      painter: stage(
                        DateTime.now().millisecondsSinceEpoch.toDouble(),
                      ),
                      size: size,
                    ),
                  ),
                );
              },
            ),
          ),
          if (!context.isPhoneLayout && !data.armed) _surfaceScore,
          Positioned.fill(
            child: IgnorePointer(
              child: _ScoreLoadOverlay(
                notation: notation,
                hasSelection: hasSelection,
              ),
            ),
          ),
        ],
      );
    }
    if (data.isPercussion && data.mode == RenderMode.synthesia) {
      // The percussion cascade (change: add-drum-kit-view): the drum score's
      // default reading surface, in Synthesia's slot. The notation modes are
      // offered alongside it (change: add-drum-notation-render) and drawn by
      // the shared Staff/Partition paths below, which engrave the percussion
      // rules. Since add-drum-scoring the cascade also carries the hit
      // sparks — on the lanes and on the kick bar — while the live score
      // itself stands over the empty corner, off the lanes.
      final l10n = AppLocalizations.of(context);
      DrumCascadePainter cascade(double nowMs) => DrumCascadePainter(
        palette: PlayPalette.of(context),
        lanes: data.presentedDrumLanes,
        notes: data.visibleNotes,
        multiVoice: spansMultipleVoices(data.notes),
        elapsedMs: data.referenceMs,
        // EXPERIMENT (drum-highway): the metre and the drawn kit moved into
        // the cascade, so it reads on the beat and lands on the drums.
        measureStartMs: data.measureStartMs,
        writtenMeasureOf: data.writtenMeasureOf,
        speed: data.speed,
        playableSurfaces: data.playableDrumSurfaces,
        beatsMs: data.tempo.beatsMs,
        struckMs: data.struckSurfacesMs,
        nowMs: nowMs,
        expectedSurfaces: data.expectedDrumSurfaces,
        waitPulse: data.awaitsNote ? _waitPulse.value : 0,
        hasKick: data.hasKickPedal,
        laneLabels: [
          for (final lane in data.presentedDrumLanes) kitPieceLabel(l10n, lane),
        ],
        kickLabel: l10n.kitPieceKick,
        labelStyle: const TextStyle(fontSize: 13),
      );
      return Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, c) {
                final size = Size(c.maxWidth, c.maxHeight);
                return Listener(
                  key: kDrumKitSurfaceKey,
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) =>
                      _onKitPointerDown(e, data, cascade(0).kitArtFor(size)),
                  onPointerUp: _onPadPointerUp,
                  onPointerCancel: _onPadPointerUp,
                  // The kit lives here now, so its clocks do too: the struck
                  // flash decays and the awaited pieces breathe even while
                  // playback is stopped, which no playhead frame would drive.
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_padFlash, _waitPulse]),
                    // The painter is rebuilt HERE, not captured from the
                    // enclosing build: it carries a wall-clock stamp, and a
                    // painter created once would freeze the flash's decay at
                    // whatever instant the surface last laid out.
                    builder: (context, _) => CustomPaint(
                      painter: cascade(
                        DateTime.now().millisecondsSinceEpoch.toDouble(),
                      ),
                      size: size,
                    ),
                  ),
                );
              },
            ),
          ),
          if (!context.isPhoneLayout && !data.armed) _surfaceScore,
          Positioned.fill(
            child: IgnorePointer(
              child: _ScoreLoadOverlay(
                notation: notation,
                hasSelection: hasSelection,
              ),
            ),
          ),
        ],
      );
    }
    if (data.mode == RenderMode.partition && !isPhone) {
      return const _PartitionView();
    }
    if (data.mode == RenderMode.synthesia) {
      final naming = namingConventionOf(context);
      return Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: SynthesiaPainter(
                palette: PlayPalette.of(context),
                layout: layout,
                notes: data.visibleNotes,
                elapsedMs: data.referenceMs,
                activeNotes: data.activeNotes,
                compact: context.isPhoneLayout,
                nameStyle: context.type.text(
                  TextSize.s13,
                  weight: FontWeight.w700,
                ),
                nameOf: data.readingAid == NoteReadingAid.off
                    ? null
                    : (note) => noteLabel(
                        note,
                        solfege: naming.solfege,
                        frenchRe: naming.frenchRe,
                        keyFifths: data.keyFifths,
                      ),
              ),
            ),
          ),
          if (!context.isPhoneLayout && !data.armed) _surfaceScore,
          if (data.hasMultipleStaves)
            Positioned(
              left: context.isPhoneLayout ? 10 : 28,
              bottom: context.isPhoneLayout ? 10 : 18,
              child: _Hands(selected: data.selectedHands),
            ),
          // Gamified sync gauge + hit sparks (shown only during a scored run).
          // Synthesia always shows the keyboard, so effects are always anchored.
          Positioned.fill(child: ScoringOverlay(layout: layout)),
          Positioned.fill(
            child: _ScoreLoadOverlay(
              notation: notation,
              hasSelection: hasSelection,
            ),
          ),
        ],
      );
    }
    // Standard staff mode (synchronized, horizontal scrolling). The score-size
    // setting scales the notation (noteScale) and narrows the look-ahead
    // window by the same factor so note size and spacing grow together; the
    // score's own note density then narrows it further (onsetGapMs) so a fast,
    // dense piece is not engraved tighter than it can be read.
    final sizeFactor = resolveScoreSize(
      ref.watch(playerPreferencesProvider.select((p) => p.scoreSize)),
      isPhone: context.isPhoneLayout,
    ).factor;
    final palette = NotationPalette.of(
      ref.watch(playerPreferencesProvider.select((p) => p.notationTheme)),
    );
    return Stack(
      children: [
        Positioned.fill(
          child: Container(
            color: palette.background,
            child: NotationHelpArea(
              drumLanes: data.isPercussion ? data.presentedDrumLanes : null,
              builder: (context, hitIndex) => CustomPaint(
                painter: StaffPainter(
                  notes: data.visibleNotes,
                  rests: data.visibleRests,
                  tieContinuations: data.visibleTieContinuations,
                  measureDecors: data.measureDecors,
                  writtenMeasureOf: data.writtenMeasureOf,
                  elapsedMs: data.referenceMs,
                  activeNotes: data.activeNotes,
                  bpm: data.bpm,
                  songEndMs: data.songEndMs,
                  keyFifths: data.keyFifths,
                  measureKeyFifths: data.measureKeyFifths,
                  measureTimes: data.measureTimes,
                  beats: data.beats,
                  beatType: data.beatType,
                  measureStartMs: data.measureStartMs,
                  noteScale: sizeFactor,
                  lookAheadMs: StaffPainter.defaultLookAheadMs / sizeFactor,
                  onsetGapMs: data.onsetGapMs,
                  measureMs: data.measureMs,
                  palette: palette,
                  hitIndex: hitIndex,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ),
        // In the staff view the sparks anchor to the keyboard line, so hide them
        // when the keyboard is hidden (the gauge still shows). A percussion
        // score shows the pad strip here, not a keyboard, so the keyboard-keyed
        // sparks have nothing to anchor to and are suppressed — the cascade is
        // where a percussion run's sparks live (change: add-drum-scoring).
        Positioned.fill(
          child: ScoringOverlay(
            layout: layout,
            showEffects: data.keyboardVisible && !data.isPercussion,
          ),
        ),
        Positioned.fill(
          child: _ScoreLoadOverlay(
            notation: notation,
            hasSelection: hasSelection,
          ),
        ),
        // First-view hint that staff symbols can be long-pressed for help
        // (change: add-notation-help). One-time, dismissible, non-blocking —
        // it hides itself once seen.
        if (notation.hasDocument)
          const Positioned(
            top: 8,
            left: 12,
            right: 12,
            child: CoachHintCallout(
              hint: CoachHint.notationHelp,
              icon: Icons.touch_app_outlined,
            ),
          ),
      ],
    );
  }
}

/// Loading / error feedback for the selected score, overlaid on the time-based
/// render modes (Synthesia, Staff) which otherwise paint a silent blank surface
/// while a fetch is in flight or after it fails. A load in progress shows a
/// spinner; a failure shows an error banner; anything else (no selection, or a
/// loaded document) renders nothing so the painter shows through.
class _ScoreLoadOverlay extends StatelessWidget {
  const _ScoreLoadOverlay({required this.notation, required this.hasSelection});

  final NotationData notation;
  final bool hasSelection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (notation.failure != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            scoreLoadFailureMessage(l10n, notation.failure!),
            textAlign: TextAlign.center,
            style: const TextStyle(color: CymbraColors.error),
          ),
        ),
      );
    }
    // A selected score with neither a document nor an error yet is still loading.
    if (hasSelection && !notation.hasDocument) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              l10n.playerScoreLoading,
              style: const TextStyle(color: CymbraColors.onSurfaceVariant),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Engraved-notation (Partition) render mode: draws the laid-out MusicXML of the
/// loaded score and re-lays it out as the available width changes. Shows a
/// loading/empty state when no score notation is available (e.g. the demo).
class _PartitionView extends ConsumerStatefulWidget {
  const _PartitionView();

  @override
  ConsumerState<_PartitionView> createState() => _PartitionViewState();
}

class _PartitionViewState extends ConsumerState<_PartitionView> {
  final ScrollController _scroll = ScrollController();

  /// The last scroll target we animated to, so we only scroll when the cursor
  /// moves to a new line (not every frame, which would restart the animation).
  double? _lastScrollTarget;

  /// Per-measure hit rectangles, refilled by the painter on every frame, so a
  /// tap maps to the measure actually engraved under it (change: add-measure-
  /// range-practice, D5).
  final List<MeasureHit> _hits = [];

  /// The first measure of an in-progress tap selection: the next tap closes the
  /// range (order-normalized). Null when no selection is under way.
  int? _pendingStart;

  /// Tap-to-select: the first tap picks the range's start, the second its end;
  /// tapping again starts a fresh selection from the tapped measure. A tap that
  /// misses every measure (header, gutter) is ignored.
  void _onScoreTap(TapUpDetails details) {
    final measure = measureAtPosition(_hits, details.localPosition);
    if (measure == null) return;
    final start = _pendingStart;
    if (start == null) {
      setState(() => _pendingStart = measure);
      return;
    }
    setState(() => _pendingStart = null);
    // setPracticeRange normalizes the order, so tapping right-to-left works.
    ref.read(playerProvider.notifier).setPracticeRange(start, measure);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Index of the system containing [measureIndex], or null if not found.
  int? _systemOf(int measureIndex, List<System> systems) {
    for (var i = 0; i < systems.length; i++) {
      if (systems[i].measures.contains(measureIndex)) return i;
    }
    return null;
  }

  /// Auto-scroll **per staff line (system)**, not per measure: the vertical
  /// target depends only on which system the cursor is in, so the view advances
  /// once when the playhead moves to a new line and stays put while it crosses
  /// measures within the same line (no back-and-forth jitter). The scroll
  /// budget goes to the **current + next** pair: the pair is centred when the
  /// viewport is tall enough, and on shorter viewports the current line hugs
  /// the top so the next line — the notes the player must read in a moment —
  /// stays fully visible below. The already-played line above earns no space
  /// (it is dimmed anyway); look-ahead is the scroll position, not an overlay.
  /// Only while playing, so manual scrolling is undisturbed when paused.
  void _followCursor(
    PlayerData data,
    List<System> systems,
    PartitionPainter painter,
  ) {
    if (!data.isPlaying) return;
    final cursor = data.measureAt(data.referenceMs);
    if (cursor == null) return;
    // The cursor index is a played slot; the engraved systems hold WRITTEN
    // measures — map through so a repeat pass scrolls back to its line.
    final sysIndex = _systemOf(data.writtenMeasureAt(cursor.index), systems);
    if (sysIndex == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (max <= 0) return; // everything fits — no scrolling
      final viewport = _scroll.position.viewportDimension;
      final lead = ((viewport - painter.systemStride * 2) / 2).clamp(
        0.0,
        viewport * 0.30,
      );
      var target = (painter.systemTopY(sysIndex) - lead).clamp(0.0, max);
      // Guarantee the NEXT line's bass staff: if the pair overflows the
      // viewport, scroll further — sacrificing up to the current line's top
      // padding (never its staves) — so the upcoming notes stay readable
      // down to the bass clef.
      if (sysIndex + 1 < systems.length) {
        final nextBottom =
            painter.systemTopY(sysIndex + 1) + painter.systemHeight;
        final needed = nextBottom - viewport; // min offset for a full next line
        if (needed > target) {
          final cap = painter.systemTopY(sysIndex) + painter.systemTopPad;
          target = math.min(needed, cap).clamp(0.0, max);
        }
      }
      // Only scroll when the line changes — re-issuing every frame would restart
      // (and stall) the animation.
      if (_lastScrollTarget != null &&
          (target - _lastScrollTarget!).abs() < 4) {
        return;
      }
      _lastScrollTarget = target;
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final notation = ref.watch(notationProvider);
    final data = ref.watch(playerProvider);

    if (notation.failure != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            scoreLoadFailureMessage(
              AppLocalizations.of(context),
              notation.failure!,
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: CymbraColors.error),
          ),
        ),
      );
    }
    if (!notation.hasDocument) {
      return const Center(
        child: Text(
          'No partition loaded — pick a score from the library.',
          style: TextStyle(color: CymbraColors.onSurfaceVariant),
        ),
      );
    }

    final sizeFactor = resolveScoreSize(
      ref.watch(playerPreferencesProvider.select((p) => p.scoreSize)),
      isPhone: context.isPhoneLayout,
    ).factor;
    final palette = NotationPalette.of(
      ref.watch(playerPreferencesProvider.select((p) => p.notationTheme)),
    );
    return Container(
      color: palette.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The scoring HUD lives in the top bar (nothing floats over the
          // engraving), so the full width is available. Systems are laid out
          // against the width divided by the score-size factor; painting at the
          // real width with a scaled staff space then restores exact size, so
          // glyphs and spacing grow together and lines re-wrap.
          final engraveWidth = constraints.maxWidth;
          final staffSpace = 12.0 * sizeFactor;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref
                .read(notationProvider.notifier)
                .setAvailableWidth(engraveWidth / sizeFactor);
          });
          final painter = PartitionPainter(
            document: notation.document!,
            systems: notation.systems,
            elapsedMs: data.referenceMs,
            measureStartMs: data.measureStartMs,
            writtenMeasureOf: data.writtenMeasureOf,
            songEndMs: data.songEndMs,
            tempo: data.tempo,
            activeNotes: data.activeNotes,
            selectedHands: data.selectedHands,
            mutedDrumPieces: data.mutedDrumPieces,
            staffSpace: staffSpace,
            palette: palette,
          );
          _followCursor(data, notation.systems, painter);
          return Stack(
            children: [
              SingleChildScrollView(
                controller: _scroll,
                // Rebuild the canvas as the view scrolls so the painter can cull
                // to the visible systems (only ~2–3 lines are engraved per frame
                // instead of the whole score — the fix for large-score lag).
                child: ListenableBuilder(
                  listenable: _scroll,
                  builder: (context, _) {
                    // The position isn't fully attached on the first build(s):
                    // guard pixels/viewport before reading them, falling back to
                    // the layout height (paints from the top — offset 0).
                    final pos = _scroll.hasClients ? _scroll.position : null;
                    final viewTop = pos != null && pos.hasPixels
                        ? pos.pixels
                        : 0.0;
                    final viewHeight = pos != null && pos.hasViewportDimension
                        ? pos.viewportDimension
                        : constraints.maxHeight;
                    // While a selection is in progress the first tapped measure
                    // is shown alone, so the pick reads back immediately.
                    final pending = _pendingStart;
                    final range = pending != null
                        ? (start: pending, end: pending)
                        : (data.practiceStartMeasure != null &&
                              data.practiceEndMeasure != null)
                        ? (
                            start: data.practiceStartMeasure!,
                            end: data.practiceEndMeasure!,
                          )
                        : null;
                    // The help area (long-press → symbol help) stays outermost
                    // since it owns the hit index the painter fills; the tap
                    // detector wraps the canvas itself. Tap and long-press are
                    // distinct gestures, so the arena resolves them apart.
                    return NotationHelpArea(
                      drumLanes: data.isPercussion
                          ? data.presentedDrumLanes
                          : null,
                      builder: (context, hitIndex) => GestureDetector(
                        // Tap-to-select the practice range directly on the score.
                        behavior: HitTestBehavior.opaque,
                        onTapUp: _onScoreTap,
                        child: CustomPaint(
                          key: const Key('partition-canvas'),
                          painter: PartitionPainter(
                            document: notation.document!,
                            systems: notation.systems,
                            elapsedMs: data.referenceMs,
                            measureStartMs: data.measureStartMs,
                            writtenMeasureOf: data.writtenMeasureOf,
                            songEndMs: data.songEndMs,
                            tempo: data.tempo,
                            activeNotes: data.activeNotes,
                            selectedHands: data.selectedHands,
                            mutedDrumPieces: data.mutedDrumPieces,
                            viewTop: viewTop,
                            viewBottom: viewTop + viewHeight,
                            staffSpace: staffSpace,
                            palette: palette,
                            hitIndex: hitIndex,
                            practiceRange: range,
                            hitRects: _hits,
                          ),
                          size: Size(
                            engraveWidth,
                            painter.heightFor(engraveWidth),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              // First-view "long-press for help" hint (change: add-notation-help),
              // shared with the staff view; hides itself once seen. (The next-line
              // peek + sync gauge were removed from the Partition view upstream.)
              const Positioned(
                top: 8,
                left: 12,
                right: 12,
                child: CoachHintCallout(
                  hint: CoachHint.notationHelp,
                  icon: Icons.touch_app_outlined,
                ),
              ),
              // Discoverability for the tap-on-score range picker: shown only
              // while paused with no range chosen, so it never clutters play.
              // Bottom-left, clear of the help hint pinned along the top.
              if (!data.isPlaying && !data.hasPracticeRange)
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: _PartitionTapHint(pending: _pendingStart != null),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Hint that the engraved score itself is a range picker (change: add-measure-
/// range-practice, D5). Shown only while paused with no range chosen; once the
/// first measure has been tapped it reads as the "now pick the end" step.
class _PartitionTapHint extends StatelessWidget {
  const _PartitionTapHint({required this.pending});

  /// Whether a first measure has already been tapped.
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const Key('partition-tap-hint'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: CymbraColors.surfaceContainerHigh.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: pending ? CymbraColors.tertiary : CymbraColors.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.touch_app_outlined,
            size: 14,
            color: CymbraColors.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            pending ? l10n.practiceToBar : l10n.practiceTapHint,
            style: const TextStyle(
              color: CymbraColors.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

/// The hands, to change before playing. A touch would throw a scored run away,
/// so during one they only name the colours; the settings still change them.
class _Hands extends ConsumerWidget {
  const _Hands({required this.selected});

  final Hand selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scored = ref.watch(performanceScorerProvider.select((s) => s.active));
    final player = ref.read(playerProvider.notifier);
    return HandChips(
      selected: selected,
      onSelected: scored
          ? null
          : (hand) {
              player.setSelectedHands(hand);
              // Another first note to wait for.
              player.arm();
            },
    );
  }
}
