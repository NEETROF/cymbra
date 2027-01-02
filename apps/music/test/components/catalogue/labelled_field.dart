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
import 'package:music/components/code_field.dart';
import 'package:music/components/labelled_field.dart';

import 'catalogue_entry.dart';

final labelledFieldSamples = CatalogueEntry(
  'labelled_field',
  (context) => [
    CatalogueSection('LabelledField, CodeField', [
      SizedBox(
        width: 280,
        child: LabelledField(label: 'E-mail', controller: _email),
      ),
      SizedBox(
        width: 280,
        child: LabelledField(
          label: 'Mot de passe',
          hint: '12 caractères au moins',
          error: '12 caractères au moins',
          obscure: true,
          controller: _password,
        ),
      ),
      SizedBox(width: 420, child: CodeField(controller: _code, alone: true)),
    ]),
  ],
);

final _email = TextEditingController(text: 'camille@exemple.fr');
final _password = TextEditingController(text: 'secret');
final _code = TextEditingController(
  text: '3f9c1a7e-58d2-4b06-9e41-c27ab0d6f135',
);
