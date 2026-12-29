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

/// Where each text of a picture is, for an exact comparison with its drawing.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Compares or replaces a picture as [inner] does. It first writes the place of
/// each text on the screen to `<folder>/<name of the picture>.json`.
class PlacesRecorder extends GoldenFileComparator {
  PlacesRecorder(this.inner, this.folder);

  final GoldenFileComparator inner;
  final String folder;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) {
    _write(golden);
    return inner.compare(imageBytes, golden);
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) {
    _write(golden);
    return inner.update(golden, imageBytes);
  }

  @override
  Uri getTestUri(Uri key, int? version) => inner.getTestUri(key, version);

  void _write(Uri golden) {
    final root = WidgetsBinding.instance.rootElement;
    if (root == null) return;
    final places = <Map<String, Object?>>[];
    void visit(Element element) {
      if (element.widget case Offstage(offstage: true)) return;
      if (element case RenderObjectElement(
        renderObject: final RenderParagraph text,
      ) when text.hasSize && text.text.toPlainText().trim().isNotEmpty) {
        final box = MatrixUtils.transformRect(
          text.getTransformTo(null),
          Offset.zero & text.size,
        );
        final style = text.text.style;
        places.add({
          'text': text.text.toPlainText(),
          'icon': style?.fontFamily?.contains('MaterialIcons') ?? false,
          'size': style?.fontSize,
          'box': [box.left, box.top, box.width, box.height],
        });
      }
      element.debugVisitOnstageChildren(visit);
    }

    visit(root);
    final name = golden.pathSegments.last.replaceAll('.png', '');
    File('$folder/$name.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(places));
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    File(
      '$folder/$name.w',
    ).writeAsStringSync('${view.physicalSize.width / view.devicePixelRatio}');
  }
}
