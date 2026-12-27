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
import 'package:music/components/search_field.dart';

import 'catalogue_entry.dart';

final searchFieldSamples = CatalogueEntry(
  'search_field',
  (context) => [
    CatalogueSection('SearchField, empty and filled', [
      for (final query in const ['', 'score'])
        SizedBox(
          width: 300,
          child: SearchField(
            hint: 'Chercher dans l’aide',
            clearLabel: 'Effacer la recherche',
            query: query,
            onChanged: (_) {},
          ),
        ),
    ]),
    CatalogueSection('SearchField on a card, and one that opens a page', [
      SizedBox(
        width: 300,
        child: SearchField(
          hint: 'Nom du compositeur',
          clearLabel: 'Effacer le nom',
          query: 'sch',
          onChanged: (_) {},
          onCard: true,
        ),
      ),
      const SizedBox(
        width: 300,
        child: SearchField.link(
          hint: 'Nom du compositeur',
          query: '',
          onTap: nothing,
          onCard: true,
        ),
      ),
    ]),
  ],
);
