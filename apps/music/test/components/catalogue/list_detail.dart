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
import 'package:music/components/list_detail.dart';

import 'catalogue_entry.dart';

final listDetailSamples = CatalogueEntry(
  'list_detail',
  (context) => [
    SizedBox(
      height: 200,
      child: ListDetail(
        count: 2,
        selected: 1,
        nameOf: (index) => const ['midir', 'Bravura'][index],
        valueOf: (_) => '1 licence',
        onSelected: (_) {},
        title: 'Bravura',
        texts: const [
          (heading: 'SIL Open Font License 1.1', body: 'Le texte.'),
        ],
      ),
    ),
  ],
);
