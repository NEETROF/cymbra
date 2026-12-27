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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';

/// The piece an open page is about, in its bar: the title, and one line under
/// it.
///
/// Drawings: `Refonte-lecteur-*`, `Refonte-etat-lecteur-*`, `Refonte-revoir-*`.
class PieceHeading extends StatelessWidget {
  const PieceHeading({super.key, required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.title(
              compact ? TitleSize.s16 : TitleSize.s20,
              weight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.muted(
            compact ? TextSize.s12 : TextSize.s14,
            weight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
