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

import 'package:music/components/short_message.dart';

import 'catalogue_entry.dart';

final shortMessageSamples = CatalogueEntry(
  'short_message',
  (context) => [
    const CatalogueSection('ShortMessage', [
      ShortMessage(
        text: 'Partition ajoutée à Pour Léa',
        action: 'Annuler',
        onAction: nothing,
      ),
      ShortMessage(
        text: 'Ce son n’a pas pu être ajouté. Réessaie.',
        failed: true,
      ),
    ]),
  ],
);
