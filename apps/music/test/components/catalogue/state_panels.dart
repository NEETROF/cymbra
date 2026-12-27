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
import 'package:music/components/state_panels.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final statePanelsSamples = CatalogueEntry(
  'state_panels',
  (context) => [
    const NoticeBanner(
      title: 'Le catalogue ne répond pas',
      text: 'Le souci vient de chez nous, pas de ta connexion.',
      icon: Icons.cloud_off,
      action: ElevatedButton(onPressed: nothing, child: Text('Réessayer')),
    ),
    SizedBox(
      height: context.metrics.compact ? 230 : 420,
      child: const EmptyState(
        title: 'Tes partitions s’affichent ici',
        text:
            'Garde un morceau du catalogue avec le cœur, '
            'ou ajoute ton propre fichier.',
        actions: [
          FilledButton(onPressed: nothing, child: Text('Voir le catalogue')),
          ElevatedButton(
            onPressed: nothing,
            child: Text('Ajouter une partition'),
          ),
        ],
      ),
    ),
  ],
);
