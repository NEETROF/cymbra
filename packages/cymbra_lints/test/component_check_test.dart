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

import 'package:cymbra_lints/cymbra_lints.dart';
import 'package:cymbra_lints/src/baseline.dart';
import 'package:cymbra_lints/src/component_check.dart';
import 'package:custom_lint_builder/custom_lint_builder.dart'
    show CustomLintConfigs;
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const styled = 'final a = Colors.red;\n';
const row =
    'final b = Card(child: Row(children: '
    '[Icon(i), Text(t), Text(u), Icon(j)]));\n';

void main() {
  late Directory app;

  setUp(() => app = Directory.systemTemp.createTempSync('component_check'));
  tearDown(() => app.deleteSync(recursive: true));

  File write(String name, String content) => File(p.join(app.path, name))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  (int, String) check([List<String> arguments = const []]) {
    final out = StringBuffer();
    final code = runComponentCheck(arguments, root: app, out: out);
    return (code, '$out');
  }

  test('an app without findings passes', () {
    write('lib/screens/a.dart', 'final a = Text(b);');
    expect(check().$1, 0);
  });

  test('names the file, and says what to do', () {
    write('lib/screens/a.dart', styled);
    final (code, out) = check();
    expect(code, 1);
    expect(out, contains('lib/screens/a.dart: 1 colours'));
    expect(out, contains('lib/theme'));
  });

  test('names both places of a repeated structure', () {
    write('lib/screens/a.dart', row);
    write('lib/screens/b.dart', row);
    final (code, out) = check();
    expect(code, 1);
    expect(out, contains('lib/screens/a.dart:1'));
    expect(out, contains('lib/screens/b.dart:1'));
    expect(out, contains('Make it one component'));
  });

  test('names the component that already does it', () {
    write('lib/components/a.dart', row);
    write('lib/screens/b.dart', row);
    expect(check().$2, contains('Use the component of lib/components/a.dart'));
  });

  test('an exception without a reason fails', () {
    write('lib/screens/a.dart', '// ignore: direct_styling\n$styled');
    final (code, out) = check();
    expect(code, 1);
    expect(out, contains('does not say why'));
  });

  group('baseline', () {
    test('accepts what was there, refuses one more', () {
      write('lib/screens/a.dart', styled);
      expect(check(['--update']).$1, 0);
      expect(check().$1, 0);
      write('lib/screens/a.dart', '$styled final c = Colors.blue;');
      expect(check().$1, 1);
      // Updating never accepts a new finding.
      expect(check(['--update']).$1, 1);
    });

    test('must be lowered once a finding is gone', () {
      write('lib/screens/a.dart', styled);
      write('lib/screens/b.dart', row + row.replaceAll(' b ', ' c '));
      check(['--update']);
      write('lib/screens/a.dart', '');
      write('lib/screens/b.dart', '');
      final (code, out) = check();
      expect(code, 1);
      expect(out, contains('Lower the baseline'));
      expect(check(['--update']).$1, 0);
      expect(check().$1, 0);
      final left = Baseline.locate(p.join(app.path, 'lib', 'a.dart'))!;
      expect(left.baseline.styling, isEmpty);
      expect(left.baseline.repeated, isEmpty);
    });

    test('cannot grow compared with the target branch', () {
      write('lib/screens/a.dart', styled);
      check(['--update']);
      final target = write('target.json', const Baseline().toJson());
      final (code, out) = check(['--against', target.path]);
      expect(code, 1);
      expect(out, contains('it grew'));
      final same = p.join(app.path, Baseline.fileName);
      expect(check(['--against', same]).$1, 0);
    });
  });

  group('custom_lint rules', () {
    Future<int> findings(rule, File file) async =>
        (await rule.testAnalyzeAndRun(file)).length as int;

    test('direct styling, above the baseline only', () async {
      final screen = write('lib/screens/a.dart', styled);
      expect(await findings(const DirectStyling(), screen), 0);
      write(Baseline.fileName, const Baseline().toJson());
      expect(await findings(const DirectStyling(), screen), 1);
      write(
        Baseline.fileName,
        const Baseline(styling: {'lib/screens/a.dart': 1}).toJson(),
      );
      expect(await findings(const DirectStyling(), screen), 0);
    });

    test('direct styling is at home in the theme', () async {
      write(Baseline.fileName, const Baseline().toJson());
      final theme = write('lib/theme/a.dart', styled);
      expect(await findings(const DirectStyling(), theme), 0);
    });

    test('exception without a reason', () async {
      final bad = write('lib/a.dart', '// ignore: repeated_structure\n');
      expect(await findings(const ExceptionWithoutReason(), bad), 1);
      final good = write(
        'lib/b.dart',
        '// ignore: repeated_structure, drawn apart on purpose\n',
      );
      expect(await findings(const ExceptionWithoutReason(), good), 0);
    });

    test('the plugin offers both rules', () {
      expect(createPlugin().getLintRules(_NoConfigs()), hasLength(2));
    });
  });
}

class _NoConfigs implements CustomLintConfigs {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
