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

/// Fades the last pixels of a list that goes on below the screen.
///
/// Drawings: `Refonte-badges-mobile`.
class FadedBottom extends StatelessWidget {
  const FadedBottom({super.key, required this.child, this.height = 24});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [1 - (height / bounds.height).clamp(0, 1), 1],
      // Only the opacity of these counts.
      colors: const [Colors.black, Colors.transparent],
    ).createShader(bounds),
    child: child,
  );
}
