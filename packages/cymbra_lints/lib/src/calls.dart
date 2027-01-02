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

/// The constructor [node] calls, as (class, named constructor or static
/// method), or null when it is not one.
///
/// Reads both a resolved tree (custom_lint) and a parsed one (command line),
/// where `Text('a')` without `const` still looks like a method call.
(String, String?)? constructorOf(AstNode node) => switch (node) {
  InstanceCreationExpression(:final constructorName) => (
    // `const EdgeInsets.all(8)` parses as the type `all` of a library.
    constructorName.type.importPrefix?.name.lexeme ??
        constructorName.type.name2.lexeme,
    constructorName.name?.name ??
        (constructorName.type.importPrefix == null
            ? null
            : constructorName.type.name2.lexeme),
  ),
  MethodInvocation(target: null, :final methodName)
      when _isType(methodName.name) =>
    (methodName.name, null),
  MethodInvocation(target: SimpleIdentifier(:final name), :final methodName)
      when _isType(name) =>
    (name, methodName.name),
  _ => null,
};

/// `Row` and `_Header` are types; `row`, `_header` and `kGap` are not.
bool _isType(String name) => RegExp(r'^_*[A-Z]').hasMatch(name);
