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

import 'package:flutter/material.dart';

import '../painters/google_mark_painter.dart';

/// The sign of a way to sign in: Google in its colours, the others in the
/// colour of the text around them.
///
/// Drawings: `Refonte-connexions-*`, `Refonte-connexion-*`.
class ProviderMark extends StatelessWidget {
  const ProviderMark.google({super.key, required this.size}) : icon = null;
  const ProviderMark.icon(IconData this.icon, {super.key, required this.size});

  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) => switch (icon) {
    final icon? => Icon(icon, size: size),
    null => CustomPaint(
      size: Size.square(size),
      painter: const GoogleMarkPainter(),
    ),
  };
}
