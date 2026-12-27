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
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue/buttons.dart';
import 'catalogue/catalogue_entry.dart';
import 'catalogue/chips.dart';
import 'catalogue/countdown_figure.dart';
import 'catalogue/edge_panel.dart';
import 'catalogue/input_card.dart';
import 'catalogue/measure_bar.dart';
import 'catalogue/message_dialog.dart';
import 'catalogue/opening_message.dart';
import 'catalogue/piece_card.dart';
import 'catalogue/player_controls.dart';
import 'catalogue/score_sheet.dart';
import 'catalogue/segmented_tabs.dart';
import 'catalogue/sheet_loading.dart';
import 'catalogue/state_panels.dart';
import 'catalogue/surfaces.dart';
import 'catalogue/switches.dart';
import 'catalogue/tour_step.dart';

/// Every shared component of the redesign, in its states.
///
/// Look here before drawing an element for a new screen. To browse it in a
/// window: `flutter run -t test/demo/component_catalogue_main.dart -d macos`.
///
/// A new component, or a small family, gets a file of its own in `catalogue/`,
/// one import and one line below, both in alphabetical order. Its golden images
/// are its own too: refresh them with
/// `flutter test --tags golden --update-goldens --name "catalogue, <name>," test/components/component_catalogue_golden_test.dart`.
///
/// It lives with the tests, so the app never ships it. The texts are samples
/// taken from the drawings.
final componentCatalogue = <CatalogueEntry>[
  buttonsSamples,
  chipsSamples,
  countdownFigureSamples,
  edgePanelSamples,
  inputCardSamples,
  measureBarSamples,
  messageDialogSamples,
  openingMessageSamples,
  pieceCardSamples,
  playerControlsSamples,
  scoreSheetSamples,
  segmentedTabsSamples,
  sheetLoadingSamples,
  statePanelsSamples,
  surfacesSamples,
  switchesSamples,
  tourStepSamples,
];

/// The whole catalogue on one page.
class ComponentCatalogue extends StatelessWidget {
  const ComponentCatalogue({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: context.tokens.background,
    child: ListView(
      children: [for (final entry in componentCatalogue) CatalogueSheet(entry)],
    ),
  );
}
