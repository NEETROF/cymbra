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
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/score_sheet.dart';
import '../l10n/gen/app_localizations.dart';
import '../painters/staff_painter.dart';
import '../services/audio_service.dart';
import '../services/notation_engine.dart';
import '../src/rust/api/musicxml.dart'
    show InstrumentKind, ScoreDocument, ScoreSummary;
import '../state/notation_playback.dart';
import '../state/note_density_core.dart';
import '../state/player_data.dart' show TimedNote;
import '../state/score_font.dart';
import '../state/score_upload_notifier.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'score_font_listener.dart';

/// The picked score as it was read, to check before adding it: engraved on one
/// line, playable at its own tempo and nothing else, with what the file says
/// about itself, read-only.
class ScoreCheckSheet extends ConsumerStatefulWidget {
  const ScoreCheckSheet({super.key, required this.summary});

  final ScoreSummary summary;

  @override
  ConsumerState<ScoreCheckSheet> createState() => _ScoreCheckSheetState();
}

class _ScoreCheckSheetState extends ConsumerState<ScoreCheckSheet>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  DerivedPlayback? _playback;
  ScoreDocument? _doc;
  double _elapsedMs = 0;
  Duration _lastTick = Duration.zero;
  bool _playing = false;
  bool _unavailable = false;

  // Audio playback: notes sorted by onset + a cursor, and the currently-sounding
  // voices so we can note-off at each note's end (the piano synth).
  List<TimedNote> _sorted = const [];
  int _nextNote = 0;
  final List<({int pitch, double endMs})> _sounding = [];

  // Cached in initState: `dispose()` must not touch `ref` (it's already disposed).
  late final AudioService _audio;

  @override
  void initState() {
    super.initState();
    _audio = ref.read(audioServiceProvider);
    _ticker = createTicker(_onTick);
    // Fire-and-forget: load the SoundFont so playback has sound (guarded natively
    // until ready). Same synth the player uses.
    _audio.init();
    _load();
  }

  Future<void> _load() async {
    final bytes = ref.read(scoreUploadNotifierProvider).file?.bytes;
    if (bytes == null) return;
    try {
      final doc = await ref.read(notationEngineProvider).parse(bytes);
      if (!mounted) return;
      final playback = notationToTimedNotes(doc);
      setState(() {
        _doc = doc;
        _playback = playback;
        _sorted = [...playback.notes, ...playback.hiddenNotes]
          ..sort((a, b) => a.startMs.compareTo(b.startMs));
      });
    } catch (e) {
      debugPrint('Score preview failed: $e');
      if (mounted) setState(() => _unavailable = true);
    }
  }

  /// Trigger note-ons/offs for the window crossed up to [nowMs] (drives sound).
  ///
  /// A percussion score sounds through the **drum** verbs, on the drum channel
  /// where a kit font's bank-128 presets live (change: add-drum-audio-channel).
  /// Sounding them melodically is what made an uploaded groove audition as
  /// piano pitches. It waits for the kit to be installed, exactly as the
  /// player does — before that the preview is honestly visual-only.
  void _fireAudio(double nowMs) {
    final percussion = _playback?.isPercussion ?? false;
    // A kit that has not finished installing means SILENT, never melodic and
    // never permanently muted: the playhead still consumes onsets (so the
    // notes already gone by do not burst out when the kit lands), and every
    // onset after it sounds normally.
    final ready =
        !percussion || ref.read(scoreFontProvider) == KitFontStatus.ready;
    _sounding.removeWhere((s) {
      if (s.endMs <= nowMs) {
        if (percussion) {
          _audio.drumOff(s.pitch);
        } else {
          _audio.noteOff(s.pitch);
        }
        return true;
      }
      // (a sounding entry only exists when it was actually sounded)
      return false;
    });
    while (_nextNote < _sorted.length && _sorted[_nextNote].startMs <= nowMs) {
      final n = _sorted[_nextNote];
      if (ready) {
        if (percussion) {
          _audio.drumOn(n.pitch);
        } else {
          _audio.noteOn(n.pitch);
        }
        _sounding.add((
          pitch: n.pitch,
          endMs: (n.startMs + n.durationMs).toDouble(),
        ));
      }
      _nextNote++;
    }
  }

  void _onTick(Duration elapsed) {
    final playback = _playback;
    if (playback == null) return;
    final dt = (elapsed - _lastTick).inMicroseconds / 1000.0;
    _lastTick = elapsed;
    final next = _elapsedMs + dt; // real time == score tempo (notes are in ms)
    _fireAudio(next);
    setState(() {
      _elapsedMs = next;
      if (_elapsedMs >= playback.songEndMs) {
        _elapsedMs = playback.songEndMs;
        _stop();
      }
    });
  }

  void _togglePlay() {
    setState(() {
      if (_playing) {
        _stop();
      } else {
        if (_elapsedMs >= (_playback?.songEndMs ?? 0)) {
          _elapsedMs = 0;
          _nextNote = 0;
          _sounding.clear();
        }
        _lastTick = Duration.zero;
        _ticker.start();
        _playing = true;
      }
    });
  }

  void _stop() {
    if (_ticker.isActive) _ticker.stop();
    _audio.allNotesOff();
    _sounding.clear();
    _playing = false;
  }

  @override
  void dispose() {
    _audio.allNotesOff();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final summary = widget.summary;
    final notifier = ref.read(scoreUploadNotifierProvider.notifier);
    final submitting = ref.watch(
      scoreUploadNotifierProvider.select((s) => s.submitting),
    );
    final titleMissing = ref.watch(
      scoreUploadNotifierProvider.select((s) => s.titleMissing),
    );
    final title = _said(summary.title);
    final composer = _said(summary.composer);

    // The preview sounds the score it just parsed, so it owns the font swap
    // for its own family — the player is not mounted here (change:
    // add-drum-audio-channel): an uploaded drum groove installs the kit and is
    // restored to the piano when this page is left.
    return ScoreFontListener(
      percussion: _playback?.isPercussion ?? false,
      child: ScoreSheet(
        // A parsed value always wins server-side, so only a missing one can be
        // typed.
        title: title != null
            ? SheetTitle(title)
            : SheetField(
                label: l10n.importFieldTitle,
                error: titleMissing ? l10n.importTitleRequired : null,
                onChanged: submitting ? null : notifier.setFallbackTitle,
              ),
        subtitle: composer != null
            ? SheetTitle(composer, quiet: true)
            : SheetField(
                label: l10n.importFieldComposer,
                quiet: true,
                onChanged: submitting ? null : notifier.setFallbackComposer,
              ),
        action: ListenButton(
          playing: _playing,
          tooltip: _playing ? l10n.importPause : l10n.importListen,
          onPressed: _playback == null ? null : _togglePlay,
        ),
        music: _music(context, l10n, compact),
        facts: [
          // The DETECTED instrument (change: add-drums-access): never a control.
          // An unknown one shows nothing at all.
          if (_instrument(l10n) case final instrument?)
            (l10n.importInstrument, instrument),
          (l10n.importMeasures, '${summary.measureCount}'),
          (l10n.importTimeSignature, summary.timeSig),
          (
            l10n.importKeySignature,
            keySignatureLabel(l10n, summary.keyFifths, short: compact),
          ),
        ],
      ),
    );
  }

  static String? _said(String? value) =>
      value == null || value.trim().isEmpty ? null : value;

  String? _instrument(AppLocalizations l10n) =>
      switch (widget.summary.instrument) {
        InstrumentKind.keyboard => l10n.instrumentKeyboard,
        InstrumentKind.percussion => l10n.instrumentDrums,
        InstrumentKind.unknown => null,
      };

  Widget _music(BuildContext context, AppLocalizations l10n, bool compact) {
    final playback = _playback;
    if (_unavailable) {
      return Center(child: Text(l10n.importPreviewUnavailable));
    }
    if (playback == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final attributes = _doc?.attributes;
    return ClipRect(
      child: CustomPaint(
        size: Size.infinite,
        painter: StaffPainter(
          notes: playback.notes,
          rests: playback.rests,
          tieContinuations: playback.tieContinuations,
          // Just before the first note until it is played, so that none looks
          // struck.
          elapsedMs: _playing || _elapsedMs > 0 ? _elapsedMs : -1,
          activeNotes: const <int>{},
          bpm: playback.bpm,
          songEndMs: playback.songEndMs,
          keyFifths: attributes?.keyFifths ?? 0,
          measureKeyFifths: playback.measureKeyFifths,
          measureTimes: playback.measureTimes,
          beats: attributes?.time.beats ?? 4,
          beatType: attributes?.time.beatType ?? 4,
          measureStartMs: playback.measureStartMs,
          // Same readability cap as the player: this preview is how the
          // uploader checks their score parsed right, so a dense one must not
          // arrive cramped.
          onsetGapMs: cachedOnsetGapMs(playback.notes),
          measureMs: medianMeasureMs(
            playback.measureStartMs,
            songEndMs: playback.songEndMs,
          ),
          palette: notationOnPaper(context),
          headColor: context.tokens.onPaper.text,
          // The staff of the drawings: 9.4 px between the lines on a phone, 17
          // elsewhere, against 12 at a scale of one.
          noteScale: compact ? .8 : 1.42,
          timeOriginFraction: compact ? .25 : .2,
          showPlayhead: _elapsedMs > 0,
        ),
      ),
    );
  }
}

/// The key signature in words. Never a key: the same signature fits a major and
/// a minor one, and a file does not say which.
String keySignatureLabel(
  AppLocalizations l10n,
  int fifths, {
  bool short = false,
}) => switch (fifths) {
  0 => short ? l10n.importKeyNoneShort : l10n.importKeyNone,
  > 0 => l10n.importKeySharps(fifths),
  _ => l10n.importKeyFlats(-fifths),
};
