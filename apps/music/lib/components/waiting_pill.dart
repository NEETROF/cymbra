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

/// The shape of a button that says what is awaited, and does nothing.
///
/// Drawings: `Refonte-accueil-provisoire-hors-rien-*`.
class WaitingPill extends StatelessWidget {
  const WaitingPill({
    super.key,
    required this.height,
    required this.padding,
    required this.gap,
    required this.background,
    required this.icon,
    required this.label,
  });

  final double height;
  final double padding;
  final double gap;
  final Color background;
  final Widget? icon;
  final Widget label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: background,
      shape: const StadiumBorder(),
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: padding),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: gap,
          children: [
            ?icon,
            Flexible(child: label),
          ],
        ),
      ),
    ),
  );
}
