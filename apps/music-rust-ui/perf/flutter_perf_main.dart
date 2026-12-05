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

/// The Flutter app, started for a measurement nobody is there to click through
/// (apps/music-rust-ui/PERF.md). It is the app's own `main`, unchanged, with a
/// script beside it that says on standard error when things happen, presses
/// what a person would press, and counts frames. Copied to
/// `apps/music/lib/perf_main.dart` for the build (`flutter build macos
/// --release -t lib/perf_main.dart`) and never committed there.
///
/// `PERF_SCRIPT` says what to do once the app is up:
///
/// - unset: nothing, the app is left on its first screen;
/// - `onboard`: go through the first-run screens to the library, as a guest;
/// - `play:<cascade|staff|partition>`: open *Ode to Joy*, start it without
///   waiting for a keyboard, in that view, and count frames for `PERF_SECONDS`.
///
/// Each line is `PERF <microseconds since 1970> <what>`.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:music/main.dart' as app;

void _say(String what) =>
    stderr.writeln('PERF ${DateTime.now().microsecondsSinceEpoch} $what');

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  _say('main');
  unawaited(
    binding.waitUntilFirstFrameRasterized.then((_) => _say('first-frame')),
  );
  unawaited(_script());
  await app.main();
}

const _library = 'Cymbra — Score Library';
const _language = 'Choose your language';

Future<void> _script() async {
  try {
    // The library for someone the app remembers; the language question on a
    // first run; the entry screen for a guest it does not remember (a build
    // without the keychain's entitlement keeps no session between launches).
    final first = await _until(
      () => _text(_library) ?? _text(_language) ?? _key('entry-guest'),
      'the first screen',
    );
    final widget = first.widget;
    final screen = widget is! Text
        ? 'entry'
        : widget.data == _library
        ? 'library'
        : 'language';
    _say('screen $screen');
    final script = Platform.environment['PERF_SCRIPT'] ?? '';
    if (script.isEmpty) return;
    switch (screen) {
      case 'language':
        await _onboard();
      case 'entry':
        await _tap(first);
        await _until(() => _text(_library), 'the library');
        await _choosePiano();
      default:
        await _choosePiano();
    }
    if (script.startsWith('play:')) await _play(script.substring(5));
    _say('done');
  } on Object catch (error) {
    _say('failed $error');
    await _shot('failed');
  }
}

/// Language, the welcome's pages, then "continue without an account".
Future<void> _onboard() async {
  await _tap(await _until(() => _key('onboarding-language-continue'), 'language'));
  for (var page = 0; page < 6; page++) {
    await _pause(600);
    if (_text(_library) != null || _key('welcome-continue') != null) break;
    final next = _key('welcome-next');
    if (next != null) await _tap(next);
  }
  final guest = _key('welcome-continue');
  if (guest != null) await _tap(guest);
  await _until(() => _text(_library), 'the library');
  await _choosePiano();
  _say('onboarded');
  await _pause(1000);
  await _shot('library');
}

/// The library asks once which instrument to start with.
Future<void> _choosePiano() async {
  for (var tries = 0; tries < 15; tries++) {
    final piano = _key('instrument-choice-keyboard');
    if (piano != null) {
      await _tap(piano);
      return;
    }
    await _pause(100);
  }
}

Future<void> _play(String view) async {
  await _tap(await _until(() => _text('Ode to Joy (theme)'), 'the score card'));
  // The pre-play sheet, over the player.
  await _tap(await _until(() => _button('Play'), 'the sheet\'s Play'));
  await _until(() => _icon(Icons.play_arrow), 'the transport');
  await _pause(500);
  // The app waits for each note by default; nobody is playing here.
  final waiting = _icon(Icons.hourglass_top);
  if (waiting != null) await _tap(waiting);
  // Asked for by name every time: the app remembers the last view used.
  final label = '${view[0].toUpperCase()}${view.substring(1)}';
  await _tap(await _until(() => _text(label), 'the $label view'));
  await _pause(300);
  await _tap(await _until(() => _icon(Icons.play_arrow), 'the transport'));
  await _until(() => _icon(Icons.pause), 'a running piece');
  // Past the count-in.
  await _pause(4000);
  final seconds = int.parse(Platform.environment['PERF_SECONDS'] ?? '15');
  final frames = <FrameTiming>[];
  void collect(List<FrameTiming> timings) => frames.addAll(timings);
  SchedulerBinding.instance.addTimingsCallback(collect);
  _say('playing $view');
  await _pause(seconds * 500);
  await _shot('playing-$view');
  await _pause(seconds * 500);
  _say('played $view');
  // The engine hands timings over once a second.
  await _pause(1500);
  SchedulerBinding.instance.removeTimingsCallback(collect);
  _say('frames ${_summary(frames, seconds)}');
}

/// What the frames of a window of `seconds` say: how many there were, how far
/// apart they began, and what each cost to build and to draw.
String _summary(List<FrameTiming> frames, int seconds) {
  if (frames.length < 2) return 'n=${frames.length}';
  final starts = [
    for (final frame in frames)
      frame.timestampInMicroseconds(ui.FramePhase.vsyncStart),
  ];
  final window = starts.where((at) => at <= starts.first + seconds * 1000000);
  final kept = window.length;
  final gaps = <double>[
    for (var i = 1; i < kept; i++) (starts[i] - starts[i - 1]) / 1000,
  ]..sort();
  double of(List<double> sorted, double part) =>
      sorted[((sorted.length - 1) * part).round()];
  final builds = [
    for (final frame in frames.take(kept))
      frame.buildDuration.inMicroseconds / 1000,
  ]..sort();
  final rasters = [
    for (final frame in frames.take(kept))
      frame.rasterDuration.inMicroseconds / 1000,
  ]..sort();
  final median = of(gaps, 0.5);
  final late = gaps.where((gap) => gap > median * 1.5).length;
  String ms(double value) => value.toStringAsFixed(2);
  return 'n=$kept per-second=${(kept / seconds).toStringAsFixed(1)} '
      'gap-median=${ms(median)} gap-p99=${ms(of(gaps, 0.99))} '
      'gap-max=${ms(gaps.last)} late=$late '
      'build-median=${ms(of(builds, 0.5))} build-p99=${ms(of(builds, 0.99))} '
      'build-max=${ms(builds.last)} '
      'raster-median=${ms(of(rasters, 0.5))} raster-p99=${ms(of(rasters, 0.99))} '
      'raster-max=${ms(rasters.last)}';
}

// --- finding and pressing, as a person would ---

Future<void> _pause(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

/// The last element `test` accepts: the topmost route's are the last.
Element? _find(
  bool Function(Widget widget) test, {
  bool Function(Element element)? where,
}) {
  Element? hit;
  void visit(Element element) {
    if (test(element.widget) || (where?.call(element) ?? false)) hit = element;
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return hit;
}

Element? _text(String text) =>
    _find((widget) => widget is Text && widget.data == text);

/// `label` on a filled button — the pre-play sheet's, not a word of the page.
Element? _button(String label) => _find((widget) => false, where: (element) {
  final widget = element.widget;
  if (widget is! Text || widget.data != label) return false;
  var filled = false;
  element.visitAncestorElements((ancestor) {
    filled = ancestor.widget is FilledButton;
    return !filled;
  });
  return filled;
});

Element? _key(String key) => _find((widget) => widget.key == ValueKey(key));
Element? _icon(IconData icon) =>
    _find((widget) => widget is Icon && widget.icon == icon);

Future<Element> _until(Element? Function() find, String what) async {
  for (var tries = 0; tries < 300; tries++) {
    final found = find();
    if (found != null) return found;
    await _pause(100);
  }
  throw StateError('never saw $what');
}

var _pointer = 0;

Future<void> _tap(Element element) async {
  // A card further down the page is brought into view first.
  if (Scrollable.maybeOf(element) != null) {
    await Scrollable.ensureVisible(element, alignment: 0.5);
    await _pause(200);
  }
  final box = element.renderObject! as RenderBox;
  final at = box.localToGlobal(box.size.center(Offset.zero));
  final binding = WidgetsBinding.instance;
  _pointer++;
  binding.handlePointerEvent(PointerDownEvent(pointer: _pointer, position: at));
  await _pause(60);
  binding.handlePointerEvent(PointerUpEvent(pointer: _pointer, position: at));
  await _pause(400);
}

/// A picture of what the app has drawn, taken by the app itself, where
/// `PERF_SHOTS` says. No screen is captured.
Future<void> _shot(String name) async {
  final directory = Platform.environment['PERF_SHOTS'];
  if (directory == null) return;
  final view = WidgetsBinding.instance.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.layer! as OffsetLayer;
  // The layer is in the screen's pixels; the picture is in points.
  final ratio = view.flutterView.devicePixelRatio;
  final image = await layer.toImage(
    Offset.zero & (view.size * ratio),
    pixelRatio: 1 / ratio,
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('$directory/flutter-$name.png')
      .writeAsBytes(bytes!.buffer.asUint8List());
}
