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
import 'package:music/components/waiting_pill.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final waitingPillSamples = CatalogueEntry(
  'waiting_pill',
  (context) => [
    CatalogueSection('WaitingPill', [
      WaitingPill(
        height: 48,
        padding: 24,
        gap: 8,
        background: context.tokens.raised,
        icon: Icon(Icons.wifi_off, color: context.tokens.text),
        label: const Text('Au retour du réseau'),
      ),
    ]),
  ],
);
