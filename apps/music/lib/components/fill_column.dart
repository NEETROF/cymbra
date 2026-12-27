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

/// Blocks one under the other; the last one goes down to the bottom of the
/// page. It scrolls when they do not fit.
class FillColumn extends StatelessWidget {
  const FillColumn({super.key, required this.children, required this.gap});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      for (final child in children.take(children.length - 1))
        SliverPadding(
          padding: EdgeInsets.only(bottom: gap),
          sliver: SliverToBoxAdapter(child: child),
        ),
      SliverFillRemaining(hasScrollBody: false, child: children.last),
    ],
  );
}
