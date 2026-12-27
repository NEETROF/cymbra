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

import '../theme/cymbra_tokens.dart';

/// The round play button, 48 wide. [ring] is the colour around it where it
/// lies over a picture.
class RoundPlayButton extends StatelessWidget {
  const RoundPlayButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.ring,
  });

  final String label;
  final VoidCallback onPressed;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final button = IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: const Icon(Icons.play_arrow, size: 28),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(48),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: tokens.accent,
        foregroundColor: tokens.onAccent,
      ),
    );
    final ring = this.ring;
    if (ring == null) return button;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: CircleBorder(
          side: BorderSide(
            color: ring,
            width: 4,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
      ),
      child: button,
    );
  }
}

/// On a phone: 30 wide, or 32, on the paper, in a touch area of 44.
class SmallPlayButton extends StatelessWidget {
  const SmallPlayButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = 30,
  });

  final String label;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    icon: CircleAvatar(
      radius: size / 2,
      backgroundColor: context.tokens.accent,
      child: Icon(Icons.play_arrow, size: 20, color: context.tokens.onAccent),
    ),
  );
}
