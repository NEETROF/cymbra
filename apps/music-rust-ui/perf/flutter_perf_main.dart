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
/// - `start`: the first screen, then what the app costs left alone on it;
/// - `onboard`: go through the first-run screens to the library, as a guest;
/// - `play:<cascade|staff|partition>`: open *Ode to Joy*, start it without
///   waiting for a keyboard, in that view, and count frames for `PERF_SECONDS`.
///
/// Each line is `PERF <microseconds since 1970> <what>`. On a phone or a tablet
/// nothing can be read from outside the app, so it also says what the system
/// knows of it: when the process was started (`spawn`), and the processor time
/// it used and the memory it holds over each window (`usage`). `PERF_EXIT` has
/// it leave once done; `PERF_SHOTS=documents` puts its pictures in the app's
/// own Documents folder.
library;

import 'dart:async';
import 'dart:ffi';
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
  final started = _started();
  if (started != null) stderr.writeln('PERF $started spawn');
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
    final script = _env('PERF_SCRIPT') ?? '';
    if (script.isEmpty) return;
    if (script == 'start') {
      // Left alone on the first screen, once start-up is over.
      await _pause(8000);
      final cpu = _cpuSeconds();
      await _pause(5000);
      _say('idle ${_usage(cpu, 5)}');
      _done();
      return;
    }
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
    _done();
  } on Object catch (error) {
    _say('failed $error');
    _say('showing ${_texts().take(12).join(' | ')}');
    await _shot('failed');
    _done();
  }
}

/// What is written on screen, for a script that lost its way.
Iterable<String> _texts() sync* {
  final seen = <String>[];
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Text && widget.data != null) seen.add(widget.data!);
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  yield* seen;
}

void _done() {
  _say('done');
  if (_env('PERF_EXIT') != null) exit(0);
}

/// Language, the welcome's pages, then "continue without an account".
Future<void> _onboard() async {
  await _tap(
      await _until(() => _key('onboarding-language-continue'), 'language'));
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
  final seconds = int.parse(_env('PERF_SECONDS') ?? '15');
  final frames = <FrameTiming>[];
  void collect(List<FrameTiming> timings) => frames.addAll(timings);
  SchedulerBinding.instance.addTimingsCallback(collect);
  final size = WidgetsBinding.instance.renderViews.first.size;
  _say('window ${size.width.round()}x${size.height.round()}');
  _say('playing $view');
  final cpu = _cpuSeconds();
  await _pause(seconds * 500);
  await _shot('playing-$view');
  await _pause(seconds * 500);
  _say('played $view');
  _say('usage ${_usage(cpu, seconds)}');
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
  var directory = _env('PERF_SHOTS');
  if (directory == null) return;
  try {
    if (directory == 'documents') {
      directory = '${_env('HOME')}/Documents';
      await Directory(directory).create(recursive: true);
    }
    await _draw('$directory/flutter-$name.png');
  } on Object catch (error) {
    _say('no picture: $error');
  }
}

Future<void> _draw(String path) async {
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
  await File(path).writeAsBytes(bytes!.buffer.asUint8List());
}

// --- what the system says of this process (Apple's systems) ---

final _system = DynamicLibrary.process();
final _malloc = _system.lookupFunction<Pointer<Void> Function(IntPtr),
    Pointer<Void> Function(int)>(
  'malloc',
);
final _free = _system
    .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
  'free',
);

/// A variable of the process's environment, asked of the system: on iOS Dart's
/// own `Platform.environment` is empty.
String? _env(String name) {
  if (!Platform.isIOS) return Platform.environment[name];
  final getenv = _system.lookupFunction<Pointer<Uint8> Function(Pointer<Uint8>),
      Pointer<Uint8> Function(Pointer<Uint8>)>('getenv');
  final asked = _malloc(name.length + 1).cast<Uint8>();
  for (var at = 0; at < name.length; at++) {
    asked[at] = name.codeUnitAt(at);
  }
  asked[name.length] = 0;
  final value = getenv(asked);
  _free(asked.cast());
  if (value == nullptr) return null;
  final bytes = <int>[];
  for (var at = 0; value[at] != 0; at++) {
    bytes.add(value[at]);
  }
  return String.fromCharCodes(bytes);
}

Pointer<T> _at<T extends NativeType>(Pointer<Void> base, int offset) =>
    Pointer<T>.fromAddress(base.address + offset);

/// When the process was started, in microseconds since 1970, by the kernel's
/// own record of it: `struct kinfo_proc` begins with that time.
int? _started() {
  if (!Platform.isIOS && !Platform.isMacOS) return null;
  final sysctl = _system.lookupFunction<
      Int32 Function(Pointer<Int32>, Uint32, Pointer<Void>, Pointer<IntPtr>,
          Pointer<Void>, IntPtr),
      int Function(Pointer<Int32>, int, Pointer<Void>, Pointer<IntPtr>,
          Pointer<Void>, int)>('sysctl');
  final room = _malloc(1024);
  // CTL_KERN, KERN_PROC, KERN_PROC_PID, this process.
  final name = room.cast<Int32>();
  name[0] = 1;
  name[1] = 14;
  name[2] = 1;
  name[3] = pid;
  final size = _at<IntPtr>(room, 16)..value = 768;
  final record = _at<Void>(room, 64);
  final failed = sysctl(name, 4, record, size, nullptr, 0);
  final at =
      _at<Int64>(record, 0).value * 1000000 + _at<Int32>(record, 8).value;
  _free(room);
  return failed == 0 ? at : null;
}

/// The processor time of all the process's threads, in seconds (`getrusage`).
double? _cpuSeconds() {
  if (!Platform.isIOS && !Platform.isMacOS) return null;
  final getrusage = _system.lookupFunction<Int32 Function(Int32, Pointer<Void>),
      int Function(int, Pointer<Void>)>('getrusage');
  final usage = _malloc(256);
  final failed = getrusage(0, usage);
  double time(int offset) =>
      _at<Int64>(usage, offset).value +
      _at<Int32>(usage, offset + 8).value / 1e6;
  final seconds = time(0) + time(16);
  _free(usage);
  return failed == 0 ? seconds : null;
}

/// The memory the system charges to the process (its "physical footprint"), in
/// megabytes: `phys_footprint` of `task_info`'s `TASK_VM_INFO`.
double? _footprintMb() {
  if (!Platform.isIOS && !Platform.isMacOS) return null;
  final taskInfo = _system.lookupFunction<
      Int32 Function(Uint32, Uint32, Pointer<Void>, Pointer<Uint32>),
      int Function(int, int, Pointer<Void>, Pointer<Uint32>)>('task_info');
  final task = _system.lookup<Uint32>('mach_task_self_').value;
  final room = _malloc(1024);
  final count = _at<Uint32>(room, 0)..value = 128;
  final info = _at<Void>(room, 64);
  final failed = taskInfo(task, 22, info, count);
  final bytes = _at<Int64>(info, 144).value;
  _free(room);
  return failed == 0 ? bytes / 1e6 : null;
}

String _usage(double? before, int seconds) {
  final now = _cpuSeconds();
  final cpu = before == null || now == null
      ? 'unknown'
      : (now - before).toStringAsFixed(2);
  final memory = _footprintMb()?.toStringAsFixed(0) ?? 'unknown';
  return 'cpu-seconds=$cpu over=$seconds.0s footprint-mb=$memory';
}
