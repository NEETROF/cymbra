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
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/theme/cymbra_type.dart';

/// The samples of one component, or of a small family.
class CatalogueEntry {
  const CatalogueEntry(this.name, this.samples);

  /// The name of its file, which also names its golden images.
  final String name;
  final List<Widget> Function(BuildContext context) samples;
}

/// The samples of one entry on the background of a page.
class CatalogueSheet extends StatelessWidget {
  const CatalogueSheet(this.entry, {super.key});

  final CatalogueEntry entry;

  @override
  Widget build(BuildContext context) => Material(
    color: context.tokens.background,
    child: Padding(
      padding: const EdgeInsets.all(Gaps.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gaps.xl,
        children: entry.samples(context),
      ),
    ),
  );
}

/// Samples side by side, under the names of what they show.
class CatalogueSection extends StatelessWidget {
  const CatalogueSection(this.title, this.children, {super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Gaps.sm,
    children: [
      Text(title, style: context.type.muted(TextSize.s14)),
      Wrap(
        spacing: Gaps.md,
        runSpacing: Gaps.md,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      ),
    ],
  );
}

/// A size for a component that fills the room it is given.
class CatalogueBox extends StatelessWidget {
  const CatalogueBox(this.child, {super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 260, height: 110, child: child);
}

void nothing() {}
void ignore(bool _) {}
