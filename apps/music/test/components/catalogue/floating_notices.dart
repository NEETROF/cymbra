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
import 'package:music/components/floating_notices.dart';

import 'catalogue_entry.dart';

final floatingNoticesSamples = CatalogueEntry(
  'floating_notices',
  (context) => [
    CatalogueSection('ReminderPill, FloatingNotice, DonePill', [
      const ReminderPill(
        icon: Icons.local_fire_department,
        text: 'Joue aujourd’hui pour garder ta série de 4 jours',
        actionLabel: 'Jouer',
        onAction: nothing,
        onClose: nothing,
      ),
      const DonePill('Tes données Music sont effacées'),
      const FloatingNotice(
        icon: Icons.local_fire_department,
        title: 'Ta série t’attend',
        text: 'Joue un morceau pour passer à 6 jours.',
        actionLabel: 'Jouer',
        onTap: nothing,
        onClose: nothing,
      ),
    ]),
  ],
);
