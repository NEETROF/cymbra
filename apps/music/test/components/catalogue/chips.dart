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
import 'package:music/components/chips.dart';

import 'catalogue_entry.dart';

final chipsSamples = CatalogueEntry(
  'chips',
  (context) => [
    const CatalogueSection('FilterPill, OptionChip, StatusChip', [
      FilterPill(
        label: 'Intermédiaire',
        selected: true,
        onPressed: nothing,
        trailing: Icons.close,
      ),
      FilterPill(
        label: 'Rythme',
        selected: false,
        onPressed: nothing,
        trailing: Icons.expand_more,
      ),
      FilterPill(
        label: 'Mis de côté',
        selected: false,
        onPressed: nothing,
        count: 4,
      ),
      OptionChip(label: 'Intermédiaire', selected: true, onPressed: nothing),
      OptionChip(label: 'Avancé', selected: false, onPressed: nothing),
      StatusChip(label: 'Hors connexion', icon: Icons.wifi_off),
      StatusChip(
        label: 'Piano connecté',
        icon: Icons.usb,
        tone: StatusTone.success,
      ),
    ]),
  ],
);
