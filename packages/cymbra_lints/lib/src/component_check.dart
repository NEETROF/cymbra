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

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:path/path.dart' as p;

import 'baseline.dart';
import 'direct_styling.dart';
import 'exceptions.dart';
import 'repeated_structure.dart';

/// Runs the component checks over the app in [root] and returns the exit code.
///
/// - `--update` lowers the baseline to what is left, and creates it the first
///   time. It never accepts a new finding.
/// - `--against <file>` also refuses a baseline above the one in that file,
///   which CI takes from the target branch.
int runComponentCheck(
  List<String> arguments, {
  required Directory root,
  required StringSink out,
}) {
  final sources = {
    for (final file in Directory(
      p.join(root.path, 'lib'),
    ).listSync(recursive: true).whereType<File>())
      if (p.posix.joinAll(p.split(p.relative(file.path, from: root.path)))
          case final name when isHandWritten(name))
        name: file.readAsStringSync(),
  };
  final repeated = findRepeated(sources);
  final current = Baseline(
    styling: {
      for (final MapEntry(key: file, value: source) in sources.entries)
        if (isScreenCode(file))
          if (findDirectStyling(
                parseString(content: source, path: file).unit,
                source,
              ).length
              case final count when count > 0)
            file: count,
    },
    repeated: {
      for (final structure in repeated) structure.key: structure.places.length,
    },
  );

  final record = File(p.join(root.path, Baseline.fileName));
  final update = arguments.contains('--update');
  if (!record.existsSync() && update) {
    record.writeAsStringSync(current.toJson());
  }
  var baseline = record.existsSync()
      ? Baseline.parse(record.readAsStringSync())
      : const Baseline();
  if (update) {
    baseline = baseline.shrunkTo(current);
    record.writeAsStringSync(baseline.toJson());
  }

  final problems = <String>[
    for (final MapEntry(key: file, value: source) in sources.entries)
      if (readExceptions(source).any((exception) => !exception.hasReason))
        '$file: an exception to a component check does not say why.\n'
            '  Write it after the rule: '
            '// ignore: $repeatedStructure, <why it must stay separate>',
    for (final MapEntry(key: file, value: count) in current.styling.entries)
      if (count > baseline.stylingIn(file))
        '$file: $count colours, text styles or shapes written directly, '
            '${baseline.stylingIn(file)} allowed.\n'
            '  Style the Flutter widget in lib/theme, or use a component of '
            'lib/components. `dart run custom_lint` shows each one.',
    for (final structure in outermost([
      for (final structure in repeated)
        if (structure.places.length > baseline.placesOf(structure.key))
          structure,
    ]))
      _describe(structure),
    if (baseline.above(current) case final stale when stale.isNotEmpty)
      'Some findings are gone, well done. Lower the baseline with '
          '`dart run cymbra_lints:component_check --update`:\n'
          '  ${stale.join('\n  ')}',
    if (_target(arguments) case final target?)
      if (baseline.above(target) case final raised when raised.isNotEmpty)
        'The baseline can only shrink, and it grew:\n  ${raised.join('\n  ')}',
  ];

  problems.forEach(out.writeln);
  out.writeln(
    problems.isEmpty
        ? 'Component check: nothing new. Left from before: '
              '${baseline.styling.length} files with direct styling, '
              '${baseline.repeated.length} repeated structures.'
        : 'Component check: ${problems.length} problem(s).',
  );
  return problems.isEmpty ? 0 : 1;
}

Baseline? _target(List<String> arguments) {
  final option = arguments.indexOf('--against');
  return option < 0
      ? null
      : Baseline.parse(File(arguments[option + 1]).readAsStringSync());
}

String _describe(Repeated structure) {
  final component = structure.places
      .where((place) => place.file.startsWith('lib/components/'))
      .firstOrNull;
  return 'The same structure (${structure.key}) is written in '
      '${structure.places.length} places:\n'
      '${structure.places.map((place) => '  $place\n').join()}'
      '  ${component == null ? 'Make it one component in lib/components.' : 'Use the component of $component.'}'
      ' If they must stay separate, write above one of them: '
      '// ignore: $repeatedStructure, <why>';
}
