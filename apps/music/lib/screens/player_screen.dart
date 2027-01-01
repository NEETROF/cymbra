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

import '../state/lesson_context.dart';
import '../state/app_area.dart';
import '../state/practice_places.dart';
import '../state/recent_pieces.dart';
import '../state/score_catalog.dart';
import '../widgets/lesson_run_summary.dart';
import '../widgets/run_step_view.dart';
import '../components/notation_sheet.dart';
import '../components/opening_bar.dart';
import '../components/opening_strip.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/drum_kit_art.dart';
import '../painters/piano_keyboard_painter.dart';
import '../painters/piano_layout.dart';
import '../painters/staff_painter.dart';
import '../painters/synthesia_painter.dart';
import '../services/clock_service.dart';
import '../state/drum_kit.dart';
import '../state/run_review.dart';
import '../state/performance_scoring.dart';
import '../state/play_sync_notifier.dart';
import '../state/player_data.dart';
import '../state/player_notifier.dart';
import '../state/player_preferences.dart';
import '../state/session_summary.dart';
import '../state/session_summary_store.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/play_palette.dart';
import '../state/coaching_notifier.dart';
import '../widgets/keep_screen_awake.dart';
import '../widgets/leave_piece_guard.dart';
import '../widgets/countdown_overlay.dart';
import '../widgets/mic_free_run_listener.dart';
import '../widgets/notation_help_area.dart';
import '../widgets/ornament_help.dart';
import '../widgets/play_reward_listeners.dart';
import '../widgets/player_bar.dart';
import '../widgets/player_measures.dart';
import '../widgets/player_page.dart';
import '../widgets/player_tour.dart';
import '../widgets/drum_staff_names.dart';
import '../widgets/drum_surface.dart';
import '../widgets/hand_chips.dart';
import '../widgets/live_score.dart';
import '../state/measure_notes.dart';
import '../state/measure_sounds.dart';
import '../state/new_ornaments.dart';
import '../state/note_label.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/player_opening.dart';
import '../widgets/score_font_listener.dart';
import '../widgets/reading_aid.dart';
import '../widgets/scoring_overlay.dart';
import '../widgets/session_summary_modal.dart';

/// Main screen of the Cymbra player: top bar, rendering area
/// (Synthesia or Staff), keyboard, and transport bar.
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
  static const double _keyboardHeightFractionPhone = 0.302;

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
    // Nothing is played while the tour is shown.
    if (ref.read(coachingProvider).tourRunning ||
        ref.read(newOrnamentsProvider).isNotEmpty) {
      return KeyEventResult.ignored;
    }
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

  void _onKitPointerDown(PointerDownEvent event, DrumKitArt art) {
    final data = ref.read(playerProvider);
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
      if (waiting && !MediaQuery.disableAnimationsOf(context)) {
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
                child: RedesignTheme(
                  child: LeavePieceGuard(child: Builder(builder: _buildPlayer)),
                ),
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
                        final keyNames = readingAidNames(
                          data,
                          solfege: naming.solfege,
                          frenchRe: naming.frenchRe,
                        );
                        final optional = data.optionalNotes;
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
                                      isPhone: context.isPhoneLayout,
                                    ),
                                  ),
                                  const Positioned.fill(
                                    child: PlayerOpeningOverlay(),
                                  ),
                                  if (data.mode == RenderMode.synthesia &&
                                      !data.isPercussion)
                                    // Over the soft shadow of the bar.
                                    Positioned.fill(
                                      child: ClipRect(
                                        child: _CascadeTop(
                                          armed: data.armed,
                                          hands:
                                              data.hasMultipleStaves &&
                                                  !data.isPlaying
                                              ? _Hands(
                                                  selected: data.selectedHands,
                                                )
                                              : null,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            // The two views where strokes fall draw the kit
                            // inside themselves; the staff gets the same one
                            // under it.
                            if (data.isPercussion &&
                                data.mode == RenderMode.staff)
                              SizedBox(
                                height: DrumKitArt.bandFor(constraints.biggest),
                                child: _drumSurface(data),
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
                                        leftHandNotes: {
                                          ...data.expectedKeysForHand(
                                            rightHand: false,
                                          ),
                                          for (final o in optional)
                                            if (o.of.staff >= 2) o.note.pitch,
                                        },
                                        optionalNotes: {
                                          for (final o in optional)
                                            o.note.pitch,
                                        },
                                        chosenWindow: data.keyboardChosenWindow,
                                        noteLabels: keyNames,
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
          const Positioned.fill(child: PlayerOpeningBar()),
          // Race-game style get-ready countdown, centred over everything.
          const Positioned.fill(child: CountdownOverlay()),
          const Positioned.fill(child: PlayerTour()),
          const Positioned.fill(child: NewOrnamentsWindow()),
        ],
      ),
    );
  }

  /// Persists the finished run and presents the summary modal, then clears the
  /// result and applies the player's chosen action.
  Future<void> _onScoredRunFinished(SessionResult result) async {
    if (ref.read(playerProvider).lessonContext case final lesson?) {
      return _onLessonRunFinished(result, lesson);
    }
    // Before anything waits: the piece as it was before this run.
    final step = _stepOf(result);
    await ref.read(sessionSummaryStoreProvider).save(result);
    final sync = ref.read(playSyncNotifierProvider.notifier);
    final run = runCountOf(result, ref.read(playerProvider));
    if (ref.read(playerProvider).isFocusRestrictedRun) {
      // A run with pieces muted is scored and shown, but never submitted
      // (change: add-practice-focus-controls, design D7): a clean groove with
      // the crashes muted is not the same achievement as a clean groove, and
      // the boards carry the same piece id either way. It IS captured as
      // practice, so isolating part of a groove never costs the player their
      // streak — the failure the tester who asked for this control had already
      // hit from the other direction.
      unawaited(
        sync
            .capturePractice(scoreId: result.pieceId, run: run)
            .catchError((Object _) {}),
      );
    } else {
      // Capture the session into the durable play-activity outbox (change: add-play-
      // activity-profile) — before any network attempt, so the stat is never lost;
      // the sender delivers it reliably (retry-until-acked). A no-op for guests.
      unawaited(sync.captureSession(result, run: run));
    }
    // Capture the score context now — the piece is unchanged after the run.
    final score = ReplayScore.fromPlayer(ref.read(playerProvider));
    if (!mounted) return;
    final outcome = await showSessionSummary(
      context,
      result,
      score: score,
      count: run,
      step: step,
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
      case (action: SummaryAction.playWhole, passage: _):
        if (ref.read(playerProvider).isPercussion) {
          player.clearDrumFocus();
        } else {
          player.setSelectedHands(Hand.both);
        }
        player.restartFromTop();
      case (:final action, passage: _):
        final next = switch (action) {
          SummaryAction.choosePiece => AfterPiece.catalogue,
          SummaryAction.myPieces => AfterPiece.home,
          SummaryAction.myScores => AfterPiece.scores,
          _ => null,
        };
        if (next != null) ref.read(nextAfterPieceProvider.notifier).go(next);
        // Quit: leave play mode and return to the previous screen (library).
        unawaited(Navigator.of(context).maybePop());
    }
  }

  /// A piece of a lesson: its result goes to the lesson only. It keeps the streak,
  /// but names no piece: it takes no place and enters no ranking (change:
  /// add-music-piece-lessons).
  Future<void> _onLessonRunFinished(
    SessionResult result,
    LessonContext lesson,
  ) async {
    unawaited(
      ref
          .read(playSyncNotifierProvider.notifier)
          .capturePractice()
          .catchError((Object _) {}),
    );
    lesson.onResult(result);
    final replay = await showLessonRunSummary(
      context,
      result,
      score: ReplayScore.fromPlayer(ref.read(playerProvider)),
      lesson: lesson,
    );
    if (!mounted) return;
    ref.read(performanceScorerProvider.notifier).clearLastResult();
    if (replay) {
      ref.read(playerProvider.notifier).restartFromTop();
    } else {
      unawaited(Navigator.of(context).maybePop());
    }
  }

  /// What the run changed for its piece, with the first measures to show.
  SummaryStep? _stepOf(SessionResult result) {
    final entry = ref.read(selectedScoreProvider);
    final pieces = ref.read(recentPiecesProvider).valueOrNull;
    if (entry == null || pieces == null) return null;
    final piece = pieces.where((p) => p.isAnyOf({entry.id})).firstOrNull;
    final player = ref.read(playerProvider);
    final step = runStepOf(
      piece,
      runCountOf(result, player),
      ref.read(practiceStepsProvider),
    );
    if (piece == null || step == null) return null;
    return (
      step: step,
      piece: piece,
      opening: ReplayScore.fromPlayer(
        player.copyWith(
          // One staff is enough, but for a hand that is missing.
          selectedHands: step.kind == RunStepKind.partial
              ? Hand.both
              : Hand.right,
          mutedDrumPieces: const {},
        ),
      ),
    );
  }

  Widget _drumSurface(PlayerData data) => DrumSurface(
    data: data,
    nowMs: ref.read(clockProvider).nowMs,
    flash: _padFlash,
    pulse: _waitPulse,
    onDown: _onKitPointerDown,
    onUp: _onPadPointerUp,
  );

  Widget _buildRenderArea(
    BuildContext context,
    PianoLayout layout,
    PlayerData data, {
    required bool isPhone,
  }) {
    // The engraved two-stave Partition view needs vertical room the short phone
    // landscape viewport doesn't have (it's unreadable there), so it's
    // unavailable on phones and falls back to the staff view. The mode toggle
    // also hides the Partition segment on phones, so this is only reached if the
    // mode was set on a larger screen before switching to a phone layout.
    if (data.isPercussion &&
        (data.mode == RenderMode.stage || data.mode == RenderMode.synthesia)) {
      return SizedBox.expand(child: _drumSurface(data));
    }
    if (data.mode == RenderMode.partition && !isPhone) {
      return const PlayerPage();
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
                openingOnsetMs: data.armed ? data.openingOnsetMs : null,
                nameStyle: context.type.text(
                  TextSize.s13,
                  weight: FontWeight.w800,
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
          // Gamified sync gauge + hit sparks (shown only during a scored run).
          // Synthesia always shows the keyboard, so effects are always anchored.
          Positioned.fill(child: ScoringOverlay(layout: layout)),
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
    // The sheet is drawn at the usual size of the device, small on a phone.
    final noteScale =
        sizeFactor / resolveScoreSize(null, isPhone: isPhone).factor;
    final theme = ref.watch(
      playerPreferencesProvider.select((p) => p.notationTheme),
    );
    final palette = notationPaletteOf(context, theme);
    final drums = drumStaffOf(
      AppLocalizations.of(context),
      data,
      compact: isPhone,
    );
    final rowAtFoot = openingPlaceOf(data, phone: isPhone) == OpeningPlace.foot;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: isPhone
                ? EdgeInsets.fromLTRB(0, 2, 0, drums == null ? 5 : 7)
                : EdgeInsets.fromLTRB(16, 6, 16, drums == null ? 18 : 8),
            child: NotationSheet(
              dark: theme == NotationTheme.dark,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: NotationHelpArea(
                      onExplain: () =>
                          ref.read(playerProvider.notifier).setPlaying(false),
                      drumLanes: data.isPercussion
                          ? data.presentedDrumLanes
                          : null,
                      moving: data.isPlaying,
                      measureOf: (sign, signs) => soundingMeasureAt(
                        data,
                        sign.descriptor.atHead
                            ? data.referenceMs
                            : signs.timeAt?.call(sign.region.center.dx) ??
                                  data.referenceMs,
                      ),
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
                          noteScale: noteScale,
                          lookAheadMs:
                              (drums == null
                                  ? StaffPainter.sheetLookAheadMs
                                  : drums.beatsAhead * drums.beatMs) /
                              noteScale,
                          drums: drums,
                          foot: !rowAtFoot
                              ? 0
                              : data.isPercussion
                              // The count ends in the air above the words.
                              ? OpeningStrip.heightOf(context) - Gaps.sm
                              : OpeningStrip.heightOf(context) + Gaps.xs,
                          onsetGapMs: data.onsetGapMs,
                          calmSpeed: StaffPainter.playerCalmSpeed,
                          measureMs: data.measureMs,
                          palette: palette,
                          hitIndex: hitIndex,
                          timeOriginFraction: 0.22,
                        ),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                  if (rowAtFoot)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: PlayerSheetFoot(
                        hands: data.hasMultipleStaves
                            ? _Hands(selected: data.selectedHands)
                            : null,
                      ),
                    )
                  else if (data.hasMultipleStaves)
                    Positioned(
                      left: 12,
                      bottom: 8,
                      child: _Hands(selected: data.selectedHands),
                    ),
                ],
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
      ],
    );
  }
}

/// What stands at the top left of the falling notes, far from those to play: the
/// score, and the [hands] while the piece does not run.
///
/// Drawings: `Refonte-ouverture-*`, `Refonte-lecteur-*`.
class _CascadeTop extends ConsumerWidget {
  const _CascadeTop({required this.armed, required this.hands});

  /// The bar that starts the piece is there: the hands go under it.
  final bool armed;
  final Widget? hands;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.isPhoneLayout;
    // A phone has no room for the score there: it is in the bar.
    final hasScore = !compact && !armed;
    final scored = ref.watch(performanceScorerProvider.select((s) => s.active));
    final above = switch ((armed, hasScore && scored)) {
      (true, _) => OpeningBar.topReachOf(context) + (compact ? Gaps.sm : 14),
      // Its second line ends above the foot of its box.
      (_, true) => 14 - LiveScore.captionLift,
      _ => compact ? 10.0 : 24.0,
    };
    return Stack(
      children: [
        Positioned(
          left: compact ? 10 : 28,
          top: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasScore)
                Padding(
                  padding: EdgeInsets.only(top: scored ? 9 : 0),
                  child: const LiveScore(size: LiveScoreSize.surface),
                ),
              if (hands case final hands?)
                Padding(
                  padding: EdgeInsets.only(top: above),
                  child: hands,
                ),
            ],
          ),
        ),
      ],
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
    final lesson = ref.watch(
      playerProvider.select((d) => d.lessonContext != null),
    );
    final player = ref.read(playerProvider.notifier);
    return HandChips(
      selected: selected,
      others: !lesson,
      onSelected: scored || lesson
          ? null
          : (hand) {
              player.setSelectedHands(hand);
              // Another first note to wait for.
              player.arm();
            },
    );
  }
}
