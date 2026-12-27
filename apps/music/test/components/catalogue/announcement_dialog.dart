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
import 'package:music/components/announcement_dialog.dart';
import 'package:music/components/badge_seal.dart';
import 'package:music/components/hero_figure.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final announcementDialogSamples = CatalogueEntry(
  'announcement_dialog',
  (context) => [
    CatalogueSection('AnnouncementDialog', [
      ColoredBox(
        color: context.tokens.scrim,
        child: AnnouncementDialog(
          picture: BadgeSeal(
            badgeId: 'virtuoso',
            size: context.metrics.compact ? 150 : 196,
          ),
          lead: 'Nouveau badge',
          title: 'Virtuose',
          text: 'Dix morceaux joués à plus de 90 %.',
          actions: const [
            TextButton(onPressed: nothing, child: Text('Voir mes badges')),
            FilledButton(onPressed: nothing, child: Text('Continuer')),
          ],
        ),
      ),
      ColoredBox(
        color: context.tokens.scrim,
        child: AnnouncementDialog(
          picture: HeroFigure(
            text: '4',
            size: context.metrics.compact ? 170 : 230,
            color: context.tokens.accent,
          ),
          lead: 'Tu passes au',
          title: 'Niveau 4',
          text: '700 points gagnés depuis tes débuts.',
          actions: const [
            TextButton(onPressed: nothing, child: Text('Voir mes points')),
            FilledButton(onPressed: nothing, child: Text('Continuer')),
          ],
        ),
      ),
    ]),
  ],
);
