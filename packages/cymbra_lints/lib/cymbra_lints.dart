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
import 'package:analyzer/error/error.dart' show ErrorSeverity;
import 'package:analyzer/error/listener.dart';
import 'package:custom_lint_builder/custom_lint_builder.dart';

import 'src/baseline.dart';
import 'src/direct_styling.dart';
import 'src/exceptions.dart';

/// Entry point read by custom_lint.
PluginBase createPlugin() => _CymbraLints();

class _CymbraLints extends PluginBase {
  @override
  List<LintRule> getLintRules(CustomLintConfigs configs) => const [
    DirectStyling(),
    ExceptionWithoutReason(),
  ];
}

/// A colour, a text style or a shape written in a screen.
///
/// A file listed in the baseline stays quiet until it gains one more.
class DirectStyling extends DartLintRule {
  const DirectStyling()
    : super(
        code: const LintCode(
          name: directStyling,
          problemMessage: '{0} is written directly in a screen.',
          correctionMessage:
              'Style the Flutter widget in lib/theme, read context.tokens / '
              'context.type, or use the component of lib/components.',
          errorSeverity: ErrorSeverity.WARNING,
        ),
      );

  @override
  void run(
    CustomLintResolver resolver,
    ErrorReporter reporter,
    CustomLintContext context,
  ) {
    final place = Baseline.locate(resolver.path);
    if (place == null || !isScreenCode(place.file)) return;
    context.registry.addCompilationUnit((CompilationUnit unit) {
      final found = findDirectStyling(unit, resolver.source.contents.data);
      if (found.length <= place.baseline.stylingIn(place.file)) return;
      for (final finding in found) {
        reporter.atNode(finding.node, code, arguments: [finding.what]);
      }
    });
  }
}

/// An exception to one of the component checks that does not say why.
class ExceptionWithoutReason extends DartLintRule {
  const ExceptionWithoutReason()
    : super(
        code: const LintCode(
          name: 'component_exception_without_reason',
          problemMessage: 'This exception does not say why it is needed.',
          correctionMessage:
              'Write the reason after the rule: '
              '// ignore: $directStyling, <why it must stay separate>',
          errorSeverity: ErrorSeverity.WARNING,
        ),
      );

  @override
  void run(
    CustomLintResolver resolver,
    ErrorReporter reporter,
    CustomLintContext context,
  ) {
    for (final exception in readExceptions(resolver.source.contents.data)) {
      if (exception.hasReason) continue;
      reporter.atOffset(
        offset: exception.offset,
        length: exception.length,
        errorCode: code,
      );
    }
  }
}
