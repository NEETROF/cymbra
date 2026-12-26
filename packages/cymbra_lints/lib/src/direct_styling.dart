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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'calls.dart';
import 'exceptions.dart';

/// Where styling belongs, plus the painters, which receive their colours.
const _homes = ['lib/theme/', 'lib/components/', 'lib/painters/'];
const _generated = ['lib/src/', 'lib/l10n/'];

/// Whether [file], relative to the app, is hand-written code that must not
/// style anything itself.
bool isScreenCode(String file) =>
    isHandWritten(file) && !_homes.any(file.startsWith);

bool isHandWritten(String file) =>
    file.startsWith('lib/') &&
    file.endsWith('.dart') &&
    !file.endsWith('.g.dart') &&
    !file.endsWith('.freezed.dart') &&
    !_generated.any(file.startsWith);

const _styles = {
  'Color', 'TextStyle', 'ButtonStyle', //
  'BoxDecoration', 'ShapeDecoration', 'BoxShadow',
  'BorderRadius', 'Radius', 'RoundedRectangleBorder', 'StadiumBorder',
  'CircleBorder', 'ContinuousRectangleBorder', 'BeveledRectangleBorder',
  'OutlineInputBorder', 'UnderlineInputBorder',
};

/// Constant colours: they cannot follow the theme.
const _palettes = {'Colors', 'CupertinoColors', 'CymbraColors'};
const _textStyleFields = {
  'fontSize',
  'fontWeight',
  'fontFamily',
  'letterSpacing',
};

/// One piece of styling, named [what] in the message.
typedef StylingFinding = ({AstNode node, String what});

/// The styling written directly in [unit], outermost only, without the ones
/// covered by a written exception.
List<StylingFinding> findDirectStyling(CompilationUnit unit, String source) {
  final visitor = _StylingVisitor();
  unit.accept(visitor);
  final exceptions = readExceptions(source);
  return [
    for (final finding in visitor.found)
      if (!exceptions.any(
        (exception) => exception.covers(
          directStyling,
          unit.lineInfo.getLocation(finding.node.offset).lineNumber - 1,
        ),
      ))
        finding,
  ];
}

class _StylingVisitor extends GeneralizingAstVisitor<void> {
  final found = <StylingFinding>[];

  @override
  void visitNode(AstNode node) {
    if (_stylingOf(node) case final what?) {
      // What it contains belongs to the same decision: one finding is enough.
      found.add((node: node, what: what));
      return;
    }
    super.visitNode(node);
  }

  static String? _stylingOf(AstNode node) {
    if (constructorOf(node) case (final type, final name)?) {
      if (_styles.contains(type)) return type;
      if (name == 'styleFrom') return '$type.styleFrom';
    }
    return switch (node) {
      PrefixedIdentifier(:final prefix, :final identifier)
          when _palettes.contains(prefix.name) &&
              identifier.name != 'transparent' =>
        '${prefix.name}.${identifier.name}',
      MethodInvocation(:final methodName, :final argumentList)
          when methodName.name == 'copyWith' &&
              argumentList.arguments.whereType<NamedExpression>().any(
                (argument) =>
                    _textStyleFields.contains(argument.name.label.name),
              ) =>
        'A text style',
      _ => null,
    };
  }
}
