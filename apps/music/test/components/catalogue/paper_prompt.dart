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
import 'package:music/components/paper_prompt.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final paperPromptSamples = CatalogueEntry(
  'paper_prompt',
  (context) => [
    CatalogueSection('PaperPrompt', [
      SizedBox(
        width: context.metrics.compact ? 430 : 660,
        height: context.metrics.compact ? 330 : 560,
        child: const PaperPrompt(
          icon: Icons.error_outline,
          refused: true,
          title: 'Fichier illisible',
          subject: 'valse.mxl',
          text: 'ne s’ouvre pas.',
          actionLabel: 'Un autre fichier',
          onAction: nothing,
          tip: 'Vérifie le fichier, ou exporte-le à nouveau.',
        ),
      ),
    ]),
  ],
);
