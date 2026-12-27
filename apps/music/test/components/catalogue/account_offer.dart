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
import 'package:music/components/account_offer.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final accountOfferSamples = CatalogueEntry(
  'account_offer',
  (context) => [
    CatalogueSection('AccountOffer', [
      SizedBox(
        width: context.metrics.compact ? 270 : 400,
        height: context.metrics.compact ? 380 : 820,
        child: const AccountOffer(
          drums: false,
          number: '+ de 1 500',
          title: 'partitions de piano avec un compte gratuit',
          text: 'Tes prochains scores te suivent.',
          main: FilledButton(
            onPressed: nothing,
            child: Text('Créer un compte'),
          ),
          quiet: TextButton(
            onPressed: nothing,
            child: Text('J’ai déjà un compte'),
          ),
        ),
      ),
    ]),
  ],
);
