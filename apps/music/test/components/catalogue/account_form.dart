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
import 'package:music/components/account_form.dart';
import 'package:music/components/labelled_field.dart';

import 'catalogue_entry.dart';

final accountFormSamples = CatalogueEntry(
  'account_form',
  (context) => [const SizedBox(height: 580, child: _Form())],
);

class _Form extends StatefulWidget {
  const _Form();

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AccountForm(
    title: 'Ajouter un mot de passe',
    fields: [
      LabelledField(label: 'E-mail', controller: _controller),
      LabelledField(
        label: 'Mot de passe',
        hint: '12 caractères au moins',
        error: 'Trop court',
        controller: _controller,
        obscure: true,
      ),
    ],
    action: const FilledButton(
      onPressed: nothing,
      child: Text('Recevoir le code'),
    ),
    note: 'On t’envoie un code pour vérifier ton adresse.',
  );
}
