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
import 'package:music/components/sign_detail.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/notation/music_signs.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final signDetailSamples = CatalogueEntry(
  'sign_detail',
  (context) => [
    CatalogueSection('SignDetail', [
      SizedBox(
        width: context.metrics.compact ? 316 : 392,
        height: context.metrics.compact ? 340 : 780,
        child: SignDetail(
          sign: MusicSign.hiHatOpen,
          copy: signCopy(
            AppLocalizations.of(context),
            MusicSign.hiHatOpen,
            percussion: true,
          ),
          words: const (
            fa: 'fa',
            sol: 'sol',
            hiHatClosed: 'fermé',
            hiHatOpen: 'ouvert',
          ),
          percussion: true,
          onListen: nothing,
        ),
      ),
    ]),
  ],
);
