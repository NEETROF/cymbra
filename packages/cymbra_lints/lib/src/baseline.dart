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
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

/// What the component checks found before they existed, recorded so they block
/// new findings only. The record can only shrink.
class Baseline {
  const Baseline({this.styling = const {}, this.repeated = const {}});

  factory Baseline.parse(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    Map<String, int> read(String key) =>
        (data[key] as Map<String, dynamic>? ?? const {}).cast<String, int>();
    return Baseline(
      styling: read('direct_styling'),
      repeated: read('repeated_structure'),
    );
  }

  static const fileName = 'component_baseline.json';

  /// File to number of direct stylings.
  final Map<String, int> styling;

  /// Structure to number of places.
  final Map<String, int> repeated;

  int stylingIn(String file) => styling[file] ?? 0;

  /// A structure is allowed once, being written somewhere.
  int placesOf(String structure) => repeated[structure] ?? 1;

  /// The baseline of the app [path] belongs to, and the path inside that app.
  /// Null outside an app that uses the checks.
  static ({Baseline baseline, String file})? locate(String path) {
    for (
      var folder = p.dirname(path);
      folder != p.dirname(folder);
      folder = p.dirname(folder)
    ) {
      final file = File(p.join(folder, fileName));
      if (!file.existsSync()) continue;
      return (
        baseline: Baseline.parse(file.readAsStringSync()),
        file: p.posix.joinAll(p.split(p.relative(path, from: folder))),
      );
    }
    return null;
  }

  /// This baseline brought down to what [current] still holds. Never up.
  Baseline shrunkTo(Baseline current) {
    Map<String, int> lower(Map<String, int> old, Map<String, int> now) => {
      for (final MapEntry(:key, :value) in old.entries)
        if (now[key] case final left?) key: math.min(value, left),
    };
    return Baseline(
      styling: lower(styling, current.styling),
      repeated: lower(repeated, current.repeated),
    );
  }

  /// The entries of this baseline that are above [other], as sentences.
  List<String> above(Baseline other) => [
    for (final MapEntry(:key, :value) in styling.entries)
      if (value > other.stylingIn(key))
        '$key: $value direct stylings, ${other.stylingIn(key)} before',
    for (final MapEntry(:key, :value) in repeated.entries)
      if (value > other.placesOf(key))
        '$key: $value places, ${other.placesOf(key)} before',
  ];

  String toJson() {
    Map<String, int> sorted(Map<String, int> map) => {
      for (final key in map.keys.toList()..sort()) key: map[key]!,
    };
    return '${const JsonEncoder.withIndent('  ').convert({'about': 'Findings older than the component checks. It can only shrink: '
        'dart run cymbra_lints:component_check --update', 'direct_styling': sorted(styling), 'repeated_structure': sorted(repeated)})}\n';
  }
}
