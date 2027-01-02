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

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:crypto/crypto.dart';

import 'calls.dart';
import 'exceptions.dart';

/// From how many elements a widget structure counts as one.
///
/// Tuned on the app as it was before the redesign: under it, most findings are
/// chance resemblances (an icon beside a text, a list tile, a drop-down).
const minElements = 6;

/// Sizes, texts and styles say what an element looks like, not how it is built.
const _notStructure = {
  'Border', 'BorderRadius', 'BorderSide', 'BoxConstraints', 'BoxShadow', //
  'Color', 'Duration', 'EdgeInsets', 'EdgeInsetsDirectional', 'Key', 'Offset',
  'Radius', 'Size', 'TextStyle', 'UniqueKey', 'ValueKey',
};

/// Named constructors of Flutter widgets. Other `Type.name(...)` calls, such as
/// `Theme.of(context)`, build nothing.
const _widgetConstructors = {
  'adaptive', 'asset', 'builder', 'count', 'custom', 'expand', 'extended', //
  'extent', 'filled', 'icon', 'large', 'memory', 'network', 'outlined', 'rich',
  'separated', 'shrink', 'small', 'square', 'tonal', 'tonalIcon',
};

/// A widget structure found in [file] at [line].
class Place {
  Place(this.file, this.line, this.node);

  final String file;
  final int line;
  final AstNode node;

  bool isInside(Place other) =>
      file == other.file &&
      node != other.node &&
      node.offset >= other.node.offset &&
      node.end <= other.node.end;

  @override
  String toString() => '$file:$line';
}

/// The same structure in several [places]. [key] names it in the baseline: its
/// outer widget, its number of elements and a fingerprint of its shape.
class Repeated {
  Repeated(this.key, this.places);

  final String key;
  final List<Place> places;
}

/// Every structure of at least [min] elements written more than once in
/// [sources] (path to content), the biggest first.
List<Repeated> findRepeated(
  Map<String, String> sources, {
  int min = minElements,
}) {
  final byShape = <String, (_Shape, List<Place>)>{};
  sources.forEach((file, source) {
    final parsed = parseString(content: source, path: file);
    final visitor = _ShapeVisitor();
    parsed.unit.accept(visitor);
    final exceptions = readExceptions(source);
    for (final (shape, node) in visitor.shapes) {
      if (shape.elements < min) continue;
      final line = parsed.lineInfo.getLocation(node.offset).lineNumber;
      if (exceptions.any((e) => e.covers(repeatedStructure, line - 1))) {
        continue;
      }
      byShape
          .putIfAbsent(shape.text, () => (shape, []))
          .$2
          .add(Place(file, line, node));
    }
  });
  return [
        for (final (shape, places) in byShape.values)
          if (places.length > 1) (shape, places),
      ]
      .map((entry) {
        final (shape, places) = entry;
        final print = sha1.convert(utf8.encode(shape.text)).toString();
        return (
          shape.elements,
          Repeated(
            '${shape.name}:${shape.elements}:${print.substring(0, 10)}',
            places,
          ),
        );
      })
      .toList()
      .sortedBySize();
}

/// Leaves out what only repeats because the structure around it does.
List<Repeated> outermost(List<Repeated> found) => [
  for (final small in found)
    if (!found.any(
      (big) =>
          big != small &&
          small.places.every(
            (place) => big.places.any((other) => place.isInside(other)),
          ),
    ))
      small,
];

extension on List<(int, Repeated)> {
  List<Repeated> sortedBySize() {
    sort((a, b) {
      final bySize = b.$1.compareTo(a.$1);
      return bySize != 0 ? bySize : a.$2.key.compareTo(b.$2.key);
    });
    return [for (final (_, repeated) in this) repeated];
  }
}

class _Shape {
  _Shape(this.name, List<_Shape> children)
    : elements = children.fold(1, (sum, child) => sum + child.elements),
      text = '$name(${children.map((child) => child.text).join(',')})';

  final String name;
  final int elements;
  final String text;
}

class _ShapeVisitor extends GeneralizingAstVisitor<void> {
  /// Every shape of the file, inner ones included.
  final shapes = <(_Shape, AstNode)>[];

  /// The shapes met directly under the element being read.
  var _children = <_Shape>[];

  @override
  void visitNamedExpression(NamedExpression node) {
    // A callback is what the element does, not what it is.
    if (RegExp('^on[A-Z]').hasMatch(node.name.label.name)) return;
    super.visitNamedExpression(node);
  }

  @override
  void visitNode(AstNode node) {
    final name = _elementOf(node);
    if (name == null) return super.visitNode(node);
    final siblings = _children;
    _children = [];
    super.visitNode(node);
    final shape = _Shape(name, _children);
    shapes.add((shape, node));
    _children = siblings..add(shape);
  }

  static String? _elementOf(AstNode node) {
    final call = constructorOf(node);
    if (call == null) return null;
    final (type, name) = call;
    if (_notStructure.contains(type)) return null;
    if (name != null && !_widgetConstructors.contains(name)) return null;
    // An empty box is a gap between two elements.
    if (type == 'SizedBox' && !_hasChild(node)) return null;
    return name == null ? type : '$type.$name';
  }

  static bool _hasChild(AstNode node) {
    final arguments = switch (node) {
      InstanceCreationExpression(:final argumentList) => argumentList,
      MethodInvocation(:final argumentList) => argumentList,
      _ => null,
    };
    return arguments?.arguments.whereType<NamedExpression>().any(
          (argument) => argument.name.label.name == 'child',
        ) ??
        false;
  }
}
