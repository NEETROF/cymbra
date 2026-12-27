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
import '../theme/cymbra_type.dart';

/// Sizes of the drawings for a number that is the subject of its card.
enum BigNumberSize {
  s58(58),
  s70(70),
  s72(72),
  s104(104),
  s112(112),
  s128(128);

  const BigNumberSize(this.size);
  final double size;
}

/// The number a card is about, in the accent colour.
///
/// Drawings: `Refonte-profil-*`, `Refonte-serie-en-cours-*`, `Refonte-points-*`.
class BigNumber extends StatelessWidget {
  const BigNumber(this.value, {super.key, required this.size});

  final int value;
  final BigNumberSize size;

  @override
  Widget build(BuildContext context) => Text(
    '$value',
    maxLines: 1,
    softWrap: false,
    style: context.type
        .title(TitleSize.s56, color: context.tokens.accent)
        .copyWith(fontSize: size.size, height: .82, letterSpacing: -3),
  );
}
