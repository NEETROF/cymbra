# Tasks

## 1. Decisions and missing drawings

- [ ] 1.1 Take the learning tunnel's lessons under Path, without its two doors and its stars
- [x] 1.2 Draw the missing screens listed by the audit, in three formats and both themes
- [ ] 1.3 Check that `remove-music-rating-deck` is released, and that the six changes in flight listed in the design are archived
- [x] 1.4 Synchronise the approved design into `design/music/`: sources, layout file, approved version; script to repeat it and list the differences
- [x] 1.5 Add the rule to `CLAUDE.md` and the pull request template: approved drawing named, screen shown next to it
- [ ] 1.6 Check in CI that a pull request changing a screen names its approved drawing

- [x] 1.7 Draw the temporary home without places, shown until `add-music-practice-places` ships

- [x] 1.8 Redraw the invitation after the first run and the sign-in page: no promise about what was played before; draw the guest catalogue with the number of scores an account opens

- [x] 1.9 Draw the settings page, with and without an account, the date of birth window and both account confirmations
- [x] 1.10 Draw the sign-in methods, the password form and the licences and credits
- [x] 1.11 Draw the summary without a passage to practise, and the one with two scores
- [x] 1.12 Draw the Community area, the home reminder and the help entry leading to Discord

## 2. Foundation

- [x] 2.1 Theme tokens with both values, bundled fonts and their licences
- [x] 2.2 Contrast test over every token pair in use
- [x] 2.3 Theme choice: device / light / dark, persisted
- [x] 2.4 Shared components: buttons, chips, cards, progress bar, tabs, dialogs, empty and error states
- [x] 2.5 Lint rules in a `packages/` custom_lint package: direct styling in a screen, exception without a reason; tests; unit added to the CI paths
- [x] 2.6 Repeated-structure check over `lib/`, with its message and tests; run by the same CI job
- [x] 2.7 Component catalogue in both themes, covered by golden images; rule added to the Flutter architecture skill

## 3. Navigation

- [x] 3.1 Rail for phone, tablet and desktop, with the instrument switch and the profile
- [x] 3.1a Path hidden for an instrument without lessons, from the last list received; back to Play when switching from Path
- [x] 3.1b Community area: Discord invitation and rankings, guest version, layout without the invitation
- [x] 3.2 Map every former entry point to its new place; test each one
- [ ] 3.3 Guest states of the signed-in areas; the first lessons shipped in the app

- [x] 3.4 Settings page: four groups, guest version, public profile switch with the date of birth, sign-out everywhere, deletion confirmed then re-authenticated
- [x] 3.4a The account menu is removed, once the home, the profile and, for a guest, the rail lead to the settings
- [x] 3.4b The gear of the settings beside the profile too: in the rail, and in the header of the home on a phone
- [x] 3.4c On a phone, an arrow from the player's own profile back to the home, in every state
- [x] 3.4d On a phone, the visibility button of the profile is a lock or a globe alone, so the name fits; it opens the choice in the settings

## 4. Screens

- [ ] 4.1 Home, catalogue and filters, path, sounds, profile
- [x] 4.1a Sound pictures: the two painters with the default picture of each instrument, and the picture of sounds the player added
- [x] 4.1b Optional model on a catalogue font, choice in the back office, models for the existing fonts: done in `add-music-sound-models`
- [x] 4.1c On the first day, the button to choose a piece is never cut: the home gets taller on a small screen
- [x] 4.1d With the first pieces, the picture of the lesson or of the kit is never crushed on a small tablet
- [x] 4.1e The card of the latest piece keeps its title, its score and its button on a small tablet and in a narrow window
- [x] 4.1f On a small tablet held upright, the home is in one column and the bar of the player on two lines
- [x] 4.1g On a small tablet held upright, the drawn kit is smaller and spread, and the score of the drums is in the bar
- [x] 4.1h Path: every lesson on one staff, the next one on the paper
- [x] 4.1i Home: places kept while the pieces arrive, pieces that wait for the network, every lesson done
- [x] 4.2 Player: cascade, staff and full score for the piano; cascade, staff and stage for the drums; painters take their colours as parameters
- [ ] 4.3 Settings, tempo shown with the speed and following it, bar selection, end-of-piece summary, mistake replay; the score shows about two seconds before a badge or level announcement, with a test of the order
- [x] 4.3a Choice of the passage to practise, a pure function; tests: tie, fewer than three notes, repeats, wrong extra notes, one hand, kit parts, one-measure piece
- [x] 4.3e Ornaments: signs on every view, hidden notes heard but not asked for, both notes accepted, first explanation and long press
- [x] 4.3b Guided tour at the second piece, once per device; the former seen state counts
- [x] 4.3c Mistake review one at a time, with the score as a second listening choice
- [x] 4.3d Help: questions, search, answers of the design in the four languages, each shown only with the feature it describes
- [ ] 4.4 Lessons, community and rankings (done), first launch, account
- [x] 4.4a Sign-in, account creation, emailed codes, forgotten password, invitation
- [x] 4.4b Lessons: the question on the paper, the answer below; a repeated wrong key named, a missed tap shown
- [x] 4.4c Lessons: an early first tap and a whole chord accepted, middle C in the middle, no answer given away by its place or its sign
- [x] 4.4d Lessons: plainer texts in the four languages, every note asked for shown first, natural sign on the lesson staff
- [x] 4.4e Lessons: the words of a diagram on its step, the notes of a question over its answers
- [x] 4.4f Shelf: the heart only means favourite, "Supprimer" only deletes an added score; the clock of the device readable in both themes
- [x] 4.4g Rankings: the row of the player is a rounded block inside the card, never against its edges
- [x] 4.4h Collections: a score is taken out from its panel, with a way back; several collections are counted; a long window shows that it scrolls
- [x] 4.4i Catalogue: its three places on one row, the collections in the "Filtres" panel
- [x] 4.4j Catalogue scores filed in a collection, kept on the device for a trial (off unless `FILING_ON_DEVICE` is set)
- [x] 4.4k Catalogue scores filed on the server: additive migration and calls, used by the app
- [x] 4.4m Deleting a collection says which catalogue scores leave "Mes partitions"
- [x] 4.4n Titles of pieces on two lines at most: home, catalogue, My scores, swap window, bar of the playing screen
- [x] 4.4l Trial kept on the device removed, once the server with those calls is deployed
- [ ] 4.5 Remaining screens; no static colour left in `lib/` outside the theme (checked by a test)

## 5. Verification

- [ ] 5.1 Golden images refreshed in both themes; rail and settings in the four languages
- [x] 5.2 Text at 130 %, screen reader labels, reduced motion, tall window on iPad
- [ ] 5.3 Frame times of the cascade on a mid-range Android device, no worse than before
- [x] 5.4 Every screen compared with its approved drawing, in three formats and both themes
      (the screens of `add-music-practice-places` are compared with that change)
- [ ] 5.5 Format, analyze, custom_lint, tests with coverage at or above 80 %
- [ ] 5.5a Usage actions listed in the design, without a title or a name
- [ ] 5.6 Store screenshots and the site showcase
- [ ] 5.7 The Music part of cymbra.app redone for the new app (text, pictures, colours, video, support and
      legal pages that name the former subscription), in the four languages: a change of its own, drawn and
      approved first, online with the app and not before

## 6. Follow-up, once the redesign is done

- [x] 6.1 Open a separate change to review the lesson content: some wording is not understandable for a beginner (starting points in the design, "Lesson content review")
