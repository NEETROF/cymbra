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

import 'package:flutter_test/flutter_test.dart';
import 'package:music/state/search_text.dart';

/// Runs the table the backend's Rust tests run too
/// (crates/musicxml-core/testdata/search_cases.json).
void main() {
  final cases =
      jsonDecode(
            File(
              '../../crates/musicxml-core/testdata/search_cases.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  List<Map<String, dynamic>> section(String name) =>
      (cases[name] as List).cast<Map<String, dynamic>>();

  test('folds a name into the same words as the server', () {
    for (final c in section('fold')) {
      expect(foldWords(c['in'] as String), c['out'], reason: '${c['in']}');
    }
  });

  test('keeps the same words of a query as the server', () {
    for (final c in section('query')) {
      expect(queryWords(c['in'] as String), c['out'], reason: '${c['in']}');
    }
  });

  test('matches as the server does, apart from its typo tolerance', () {
    for (final c in section('match')) {
      final names = (c['names'] as List).cast<String>();
      final expected = c['typo'] == true ? false : c['matches'] as bool;
      expect(
        matchesNames(c['query'] as String, names),
        expected,
        reason: '"${c['query']}" in $names',
      );
    }
  });
}
