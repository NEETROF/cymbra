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

import 'dart:ui';

/// Colours of the drum kit as an object: lacquered shells, ivory heads and
/// brass, the same in both themes. A lit piece takes the tint of the limb that
/// plays it.
abstract final class KitColors {
  static const shell = Color(0xFF7A2333);
  static const shellEdge = Color(0xFF4F1521);
  static const shellText = Color(0xFFFFFFFF);
  static const hoop = Color(0xFFCFC7B8);
  static const hoopShade = Color(0xFFA79F92);
  static const rim = Color(0xFFE6DECF);
  static const head = Color(0xFFF7F1E3);
  static const headText = Color(0xFF221C2B);
  static const patch = Color(0xFFE3D8C2);
  static const brass = Color(0xFFDCCB9F);
  static const brassEdge = Color(0xFF8A7647);
  static const brassRing = Color(0xFFA8925E);
  static const brassBell = Color(0xFFB79F66);

  static const litHead = Color(0xFFA9CBFF);
  static const litBrass = Color(0xFFCFE0FF);
  static const litRing = Color(0xFF6E93CE);
  static const litBell = Color(0xFF7FB2FF);
  static const litKick = Color(0xFFFFD9A3);
}
