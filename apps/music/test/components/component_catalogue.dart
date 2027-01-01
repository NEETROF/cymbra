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

import 'catalogue/account_offer.dart';
import 'catalogue/activity_calendar.dart';
import 'catalogue/activity_grid.dart';
import 'catalogue/announcement_dialog.dart';
import 'catalogue/auth_panels.dart';
import 'catalogue/badges.dart';
import 'catalogue/buttons.dart';
import 'catalogue/catalogue_entry.dart';
import 'catalogue/chips.dart';
import 'catalogue/choice_menu.dart';
import 'catalogue/countdown_figure.dart';
import 'catalogue/day_card.dart';
import 'catalogue/discord_invitation.dart';
import 'catalogue/drums_offer_dialog.dart';
import 'catalogue/edge_panel.dart';
import 'catalogue/filter_panel.dart';
import 'catalogue/first_launch_cards.dart';
import 'catalogue/floating_notices.dart';
import 'catalogue/form_choices.dart';
import 'catalogue/form_dialog.dart';
import 'catalogue/form_window.dart';
import 'catalogue/ghost_block.dart';
import 'catalogue/input_card.dart';
import 'catalogue/invitation_card.dart';
import 'catalogue/kit_picture.dart';
import 'catalogue/labelled_field.dart';
import 'catalogue/language_menu.dart';
import 'catalogue/lesson_answers.dart';
import 'catalogue/list_card.dart';
import 'catalogue/list_detail.dart';
import 'catalogue/measure_bar.dart';
import 'catalogue/message_dialog.dart';
import 'catalogue/mistake_review.dart';
import 'catalogue/notation_sheet.dart';
import 'catalogue/note_views.dart';
import 'catalogue/notice_dialog.dart';
import 'catalogue/opening_message.dart';
import 'catalogue/ornament_explanation.dart';
import 'catalogue/page_frame.dart';
import 'catalogue/page_parts.dart';
import 'catalogue/paper_prompt.dart';
import 'catalogue/pick_window.dart';
import 'catalogue/picture_window.dart';
import 'catalogue/piece_card.dart';
import 'catalogue/piece_heading.dart';
import 'catalogue/piece_panel.dart';
import 'catalogue/piece_tile.dart';
import 'catalogue/piece_title.dart';
import 'catalogue/pill_menu.dart';
import 'catalogue/player_controls.dart';
import 'catalogue/points.dart';
import 'catalogue/practice_ring.dart';
import 'catalogue/provider_button.dart';
import 'catalogue/question_tile.dart';
import 'catalogue/quiet_buttons.dart';
import 'catalogue/ranking.dart';
import 'catalogue/round_button.dart';
import 'catalogue/run_summary.dart';
import 'catalogue/score_file_row.dart';
import 'catalogue/score_sheet.dart';
import 'catalogue/search_field.dart';
import 'catalogue/segmented_tabs.dart';
import 'catalogue/setup_bars.dart';
import 'catalogue/setup_pages.dart';
import 'catalogue/sheet_loading.dart';
import 'catalogue/short_message.dart';
import 'catalogue/side_panel.dart';
import 'catalogue/sign_bubble.dart';
import 'catalogue/sign_card.dart';
import 'catalogue/sign_detail.dart';
import 'catalogue/sound_card.dart';
import 'catalogue/sound_hero.dart';
import 'catalogue/sound_pictures.dart';
import 'catalogue/state_panels.dart';
import 'catalogue/status_line.dart';
import 'catalogue/streak.dart';
import 'catalogue/success_notice.dart';
import 'catalogue/surfaces.dart';
import 'catalogue/switches.dart';
import 'catalogue/tour_step.dart';
import 'catalogue/waiting_pill.dart';
import 'catalogue/whole_line.dart';
import 'catalogue/window_rows.dart';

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
  accountOfferSamples,
  activityCalendarSamples,
  activityGridSamples,
  announcementDialogSamples,
  authPanelsSamples,
  badgesSamples,
  buttonsSamples,
  chipsSamples,
  choiceMenuSamples,
  countdownFigureSamples,
  dayCardSamples,
  discordInvitationSamples,
  drumsOfferDialogSamples,
  edgePanelSamples,
  filterPanelSamples,
  firstLaunchCardsSamples,
  floatingNoticesSamples,
  formChoicesSamples,
  formDialogSamples,
  formWindowSamples,
  ghostBlockSamples,
  inputCardSamples,
  invitationCardSamples,
  kitPictureSamples,
  labelledFieldSamples,
  languageMenuSamples,
  lessonAnswersSamples,
  listCardSamples,
  listDetailSamples,
  measureBarSamples,
  messageDialogSamples,
  mistakeReviewSamples,
  notationSheetSamples,
  noteViewsSamples,
  noticeDialogSamples,
  openingMessageSamples,
  ornamentExplanationSamples,
  pageFrameSamples,
  pagePartsSamples,
  paperPromptSamples,
  pickWindowSamples,
  pictureWindowSamples,
  pieceCardSamples,
  pieceHeadingSamples,
  piecePanelSamples,
  pieceTileSamples,
  pieceTitleSamples,
  pillMenuSamples,
  playerControlsSamples,
  pointsSamples,
  practiceRingSamples,
  providerButtonSamples,
  questionTileSamples,
  quietButtonsSamples,
  rankingSamples,
  roundButtonSamples,
  runSummarySamples,
  scoreFileRowSamples,
  scoreSheetSamples,
  searchFieldSamples,
  segmentedTabsSamples,
  setupBarsSamples,
  setupPagesSamples,
  sheetLoadingSamples,
  shortMessageSamples,
  sidePanelSamples,
  signBubbleSamples,
  signCardSamples,
  signDetailSamples,
  soundCardSamples,
  soundHeroSamples,
  soundPicturesSamples,
  statePanelsSamples,
  statusLineSamples,
  streakSamples,
  successNoticeSamples,
  surfacesSamples,
  switchesSamples,
  tourStepSamples,
  waitingPillSamples,
  wholeLineSamples,
  windowRowsSamples,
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
