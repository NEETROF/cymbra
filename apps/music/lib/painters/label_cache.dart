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

import 'package:flutter/painting.dart';

import 'smufl.dart';

final _labels = <(String, TextStyle, double, Color), TextPainter>{};

/// A word laid out once, for painters that write the same few words at every
/// frame.
TextPainter cachedLabel(
  String text,
  TextStyle style,
  double size,
  Color color,
) {
  final key = (text, style, size, color);
  final known = _labels[key];
  if (known != null) return known;
  // A piece has a few dozen names and a few hundred measures; the limit only
  // guards against a window being resized for a long time.
  if (_labels.length > 1500) {
    for (final label in _labels.values) {
      label.dispose();
    }
    _labels.clear();
  }
  return _labels[key] = TextPainter(
    text: TextSpan(
      // The text fonts have no ♯; the music font draws it at another scale.
      text: text.replaceAll('♯', '#'),
      style: style.copyWith(
        color: color,
        fontSize: size,
        height: 1.1,
        // ♭ is not in every text font either.
        fontFamilyFallback: const [Smufl.fontFamily],
      ),
    ),
    maxLines: 1,
    textDirection: TextDirection.ltr,
  )..layout();
}
