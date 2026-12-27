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

/// 32 high, in a touch area as high as the header.
class HeaderPill extends StatelessWidget {
  const HeaderPill({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
    required this.children,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkResponse(
      onTap: onTap,
      radius: 24,
      child: Center(
        widthFactor: 1,
        child: Container(
          height: 32,
          padding: EdgeInsets.symmetric(
            horizontal: children.length > 1 ? 11 : 6,
          ),
          decoration: ShapeDecoration(
            color: color,
            shape: const StadiumBorder(),
          ),
          child: Row(spacing: 5, children: children),
        ),
      ),
    ),
  );
}
