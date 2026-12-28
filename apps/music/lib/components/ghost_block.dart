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

/// Where a text, a picture or a button will appear, while it is on its way.
///
/// Drawings: `Refonte-etat-chargement-*`,
/// `Refonte-accueil-provisoire-attente-*`.
class GhostBlock extends StatelessWidget {
  const GhostBlock({
    super.key,
    this.width,
    this.height,
    this.radius = 7,
    this.onPage = false,
  });

  final double? width;
  final double? height;
  final double radius;

  /// Directly on the page rather than on a card.
  final bool onPage;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: onPage ? context.tokens.surface : context.tokens.raised,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}
