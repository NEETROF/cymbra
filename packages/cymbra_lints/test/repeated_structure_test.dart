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

import 'package:cymbra_lints/src/repeated_structure.dart';
import 'package:test/test.dart';

/// A notice: 7 elements.
String notice({
  String title = 'Offline',
  String gap = '8',
  String action = 'retry',
  String above = '',
}) =>
    '''
Widget build(BuildContext context) {
  $above
  return Card(
    child: Padding(
      padding: EdgeInsets.all($gap),
      child: Row(children: [
        const Icon(Icons.cloud_off),
        SizedBox(width: $gap),
        Text('$title', style: Theme.of(context).textTheme.bodyMedium),
        TextButton(onPressed: () => $action(Request()), child: Text('Again')),
      ]),
    ),
  );
}''';

void main() {
  test('the same structure in two files, whatever its texts and sizes', () {
    final found = findRepeated({
      'lib/a.dart': notice(),
      'lib/b.dart': notice(title: 'Broken', gap: '24', action: 'reload'),
    });
    final repeated = outermost(found).single;
    expect(repeated.key, startsWith('Card:7:'));
    expect(repeated.places.join(' '), 'lib/a.dart:3 lib/b.dart:3');
  });

  test('the same structure twice in one file', () {
    final file = '${notice()}\n${notice(title: 'Other')}';
    expect(outermost(findRepeated({'lib/a.dart': file})), hasLength(1));
  });

  test('another structure is not a repeat', () {
    final other = notice().replaceAll('TextButton', 'FilledButton');
    expect(
      findRepeated({'lib/a.dart': notice(), 'lib/b.dart': other}),
      isEmpty,
    );
  });

  test('a small resemblance is not a repeat', () {
    const small = 'final a = Row(children: [Icon(b), Text(c)]);';
    expect(findRepeated({'lib/a.dart': small, 'lib/b.dart': small}), isEmpty);
  });

  test('a written exception leaves the structure out', () {
    final excepted = notice(
      above: '// ignore: repeated_structure, drawn apart on purpose',
    );
    final found = findRepeated({
      'lib/a.dart': notice(),
      'lib/b.dart': excepted,
    });
    expect(outermost(found).where((r) => r.key.startsWith('Card')), isEmpty);
  });
}
