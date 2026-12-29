# Design

## Context

Design source: four private design documents: "Cymbra Music, écrans et refonte" (piano and shared screens), "Cymbra Music, refonte batterie" (drums), "Cymbra Music, refonte, suite des écrans" (piano and drums, screens numbered 178 to 322, one page per theme) and "Cymbra Music, refonte, thème clair" (light version of 137 screens, same numbers). A document holds 512 files at most, hence the split. "Drums N" below is column N of the second one.

Colours are static constants in `apps/music/lib/theme/cymbra_theme.dart`, always dark, and
about 90 Dart files use them or raw colours. No font is bundled for text. The app is locked in
landscape, which the drawings assume.

## Goals / Non-Goals

**Goals:** both themes on every screen; no screen left in the old look in a release.

**Non-Goals:** the three places and My scores; changing the colour convention of the hands.

## Decisions

1. **Semantic tokens in a theme extension**, read from the context, replace the static
   constants. A static constant cannot follow a theme change. Painters receive their colours
   as parameters, so they repaint when the theme changes.

   | Token | Dark | Light |
   |---|---|---|
   | background | `#15121B` | `#E8E4EE` |
   | surface | `#1F1B28` | `#FAF9FC` |
   | raised | `#2C2738` | `#DDD6E8` |
   | line | `#3D364C` | `#C9C0D6` |
   | text | `#F5F0E6` | `#1D1726` |
   | muted text | `#B8AFC2` | `#5D5369` |
   | accent / on accent | `#C6ABFF` / `#1D1230` | `#5B2BC4` / `#FFFFFF` |
   | right hand | `#7FB2FF` | `#1D5FD6` |
   | left hand | `#FFB454` | `#A85E00` |
   | success | `#79E2B0` | `#0D704A` |
   | paper | `#F7F1E3` | `#FFFBF0` |

2. **Fonts are bundled, not downloaded** (Bricolage Grotesque for titles, Instrument Sans for
   text), because guests are fully offline. Their licences join the licences screen.
3. **The app theme and the notation theme stay separate settings.** The paper / dark choice
   for sheet music already exists and is not overridden by the app theme.
4. **The rail follows existing visibility rules**: drums hidden when their flag is off,
   signed-in destinations offer sign-in to a guest instead of disappearing.
   The areas have their own navigator beside the rail: a page opened from one of them (help,
   profile, licences) keeps the rail, as drawn. What is drawn without it covers the window: the
   player, lessons, adding a score, sign-in and adding a password. The system's back button returns
   to Play. The settings open from a gear beside the profile, or beside the sign-in for a guest: in
   the rail, so from every area, or in the header of the home on a phone, whose rail has neither.
   The profile keeps its own gear. (Decided on 2026-12-28: a player looking for the language had not
   found the settings, then only in the profile.) On a phone, where the rail does not show it, the
   player's own profile has an arrow back to the home. (Decided on 2026-12-28, after a phone trial.)
   Beside it, the visibility button is a lock or a globe alone: with its text, short names were cut.
   An icon does not say that a tap would make the profile public, so it opens the privacy group of the
   settings instead of changing anything.
5. **Migrate by screen on a long branch, `final/music-redesign`, without a switch.** The branch
   alone keeps the unfinished redesign out of the releases, which would otherwise show two looks
   side by side; it reaches `main` in one pull request, once everything is validated. Inside the
   branch, `MaterialApp` keeps the former theme and each redesigned screen is wrapped in
   `RedesignTheme`, so a screen not redesigned yet never mixes the two looks. With the last screen,
   `MaterialApp` takes the new theme and the wrapper is removed.

## Order of the redesign

| Step | Changes | Server work |
|---|---|---|
| 0 | `remove-music-rating-deck` | none |
| 0 | `include-catalogue-scores-in-music`, independent, as early as possible | a mark and its checks |
| 1 | `add-music-opening-notes` | summary, completion pass; deployed before step 2 |
| 1 | `extend-music-catalogue-filters`, `split-music-season-leaderboards`, `extend-music-list-details` | filters, suggestions, archives, three details; deployed before step 2 |
| 2 | `restyle-music-app`, `open-music-pieces-directly`, `ask-music-instrument-at-first-launch`, and the app entry points of `add-discord-notifications` (tasks 7.3 to 7.5) | none; the site redirect goes online before the release |
| 3 | `add-music-practice-places`, on the device first, then synchronised | progress record, second part only |
| 4 | choice of the sound pictures in the back office | one field; the default pictures ship in step 2 |

`make-music-free` is independent and can ship at any step. Between steps 2 and 3 the home has no
places: that temporary home is drawn and approved (drawings 186 to 189, and 291 to 306 for the first day,
with and without an account, and offline; 307 to 322 for the first pieces and unconnected drums).

Until the places ship:

- Drawings 81, 83, 159 and 200, which name them, are not the reference for the home.
- **One to four pieces played**: the last one in the big card, the first lesson (or the kit) and the week
  beside it, and below the other pieces played, completed with included pieces marked "À découvrir".
  The full home starts at five pieces; an empty slot is completed the same way.
- **No "Tous" button**: it opens "Mes scores", which comes with the places.
- **A piece without a score on the whole piece** says "Pas encore de score", without a percentage or bar.
- **Drums not connected**: the kit card says so and its button opens the answer of the help.

## Community and Discord

Decided with the product owner on 2026-12-26: Discord is put forward in the redesign.

- The rail entry "Classements" becomes **"Communauté"**. It holds the Discord invitation, then the
  rankings: a band at the top on desktop and tablet, a card at the bottom left on a phone, where "Ta
  place" loses its explanation (the help keeps it).
- **The home** carries a reminder: a band at the bottom on desktop and tablet, a "Discord" button in the
  header on a phone. It is not shown offline, where it could not open.
- **The help** ends its list of questions with "Tu n'as pas trouvé ?" and "Demander sur Discord".
- A guest sees the three of them: Discord needs no Cymbra account.
- "Dès 13 ans", Discord's own minimum age, is written wherever the drawing has room for it.
- Rankings of a single piece stay on the piece, in the catalogue.

Same drawing numbers as before; the menu changed on every drawing that shows it. The behaviour of the
button (stable address, flag, failure) is in `add-discord-notifications`, `music-community-invite`.

## Decisions after the impact review

An audit compared every drawing with what the app and the server can provide. Its points are settled
one by one with the product owner.

**Without an account** (2026-12-23):

- **Nothing played before the account is kept in it**: no score, point, streak day or place. It
  avoids mixing two people on a shared device. The two drawings that said otherwise are replaced:
  the invitation by drawings 190 to 192, the sign-in page by 193 and 194.
- **The first lessons are open and shipped in the app**, so they work offline; the next ones ask for
  an account. No server change: a guest stays fully offline.
- **The catalogue shows the included pieces**, then invites to create an account, with the number of
  scores that opens. The number is per instrument, rounded down ("more than 1,500 scores"), written
  in the app and refreshed at each release, so a guest makes no call. When it is too small to be an
  argument, the text says "discover all the drum scores" without a number. It is shown only once
  the app is free, because until then an account does not open everything.

**Included content** (2026-12-23):

- Ten pieces, five per instrument, all copies of catalogue scores: see
  `include-catalogue-scores-in-music`.
- The two default sounds stay in the app. Downloading them would delay the first note.
- Rejected for now: a server flag opening chosen content without an account. The files are small, and
  a guest would no longer be offline.

**App settings** (2026-12-24, piano drawings 149 to 167):

- One page, four groups, approved in three formats and both themes. No subscription row: the app
  becomes free. No notifications group: the app declares no category today, so it would be empty.
- A guest gets Appearance and About. Statistics are not offered to a guest because none are sent
  without an account.
- Deletion is confirmed before the identity is checked, the reverse of today: the player reads the
  consequences before being sent to Google or Apple. The two gates remain, so safety is unchanged.
- The date of birth is three lists, so no keyboard covers the window on a phone in landscape.
- The pages opened from it are approved too (drawings 168 to 175): sign-in methods, removal of one,
  adding a password, licences and credits. The last remaining method shows "your only way in" instead
  of a remove button. Adding a password reuses the account form, then the existing e-mailed code page.
- Someone who already has a password finds "change my password": the forgotten-password pages already
  drawn, which sign every device out (decided on 2026-12-26). No server change.
- Credits list the included pieces and sounds with their author and licence. "Blues shuffle" is a
  working title. The software licences open in the standard Flutter list, which has no drawing.

**Path for the drums** (2026-12-24):

- All 42 published lessons are for the piano, so the drum rail has no Path. It comes back by itself
  with the first drum lesson. Rejected: a "coming later" page, which promises without a date, and
  showing the piano lessons, most of which need a keyboard.
- The drum menu then has four entries and moves up by one; the 69 drum drawings with a menu are
  corrected and approved. The clickable prototype follows them.

**Details the server could not provide** (2026-12-24):

- **Key of an added score**: a score file gives the number of sharps or flats, which fits a major and
  a minor key. The check screen shows the key signature, never a guessed key.
- **Kit filters** and **composer suggestions**: kept, with their server work, in
  `extend-music-catalogue-filters`.
- **Season ranking per instrument**: kept, in `split-music-season-leaderboards`.

**End of a piece** (2026-12-25):

- **Passage to practise**: the two measures in a row with the most notes to redo, from three notes.
  Computed on the device from the judgment of each note, without the server. Rejected: a passage that
  grows to eight measures, too long to repeat for a beginner; the first passage with a mistake, which
  can hide the real difficulty.
- In a piece with repeats, measures are the written ones: mistakes of both passes add up.
- **Best combo removed** from the screen, still recorded. It does not help to progress, and its name
  reads like the streak of days.
- The summary without a passage, and the one with two scores, are drawn and approved (drawings 178 to 185, third design
  document). In a run with no mistake at all, the first measures of the piece take the place of the excerpt.

**Rules the drawings do not say** (2026-12-26):

- **Guided tour at the second piece** (product decision). The very first piece already shows the
  settings once; five more steps would come before the first note.
- **Leaving a piece early asks nothing** (product decision): see `remove-music-rating-deck`.
- **Suggested pieces**: the only suggestions are the three included pieces of an empty home. Rejected:
  suggestions computed from the player's level, which nothing measures yet. The list "free, same level"
  of the paid-piece drawing is built only the day a paid piece exists.
- **Curve of the tries**: the last twenty on the whole piece, kept in the progress record so that
  pruning does not cut it. See `add-music-practice-places`.
- **Past seasons**: every closed season, newest first, about twelve a year. See
  `split-music-season-leaderboards`.
- **Name of the piece in the points history, collection on a score, length of a piece**: three server
  additions in `extend-music-list-details`.
- **Name of a sound**: its picture model gives the title in the player's language, its own name comes
  below. Until step 4 gives a model to the catalogue sounds, the title is the sound's own name.
- **Proposed sounds**: waiting, refused with the reason, accepted. The app already receives these states.
- **Level**: the app shows the server's level plus one everywhere, so a new player is at level 1
  (product decision, 2026-12-27).
- **Collections** hold the player's own scores only, as today (product decision, 2026-12-27). The
  drawings show only such scores.
- **Certification of a proposal**: the player certifies the right to distribute the score or the sound, as
  today (product decision, 2026-12-27).
- **Two deletions**: the settings offer "Erase my Music data", which keeps the Cymbra account and the other
  apps, and "Delete my Cymbra account", which erases everything everywhere. What was published in the
  catalogue stays online in both cases. The first one needs a server function that does not exist yet: it
  comes with its own change, and its line is not shown before that.
- **Paper background**: at the update, every player gets it once, whatever they had chosen; they can then
  change it (product decision, 2026-12-27).
- **Kit settings on a phone** also lead to the page that shows the strokes live.
- **Message of a waiting piece on the piano staff** (`Refonte-ouverture-portee-*`): on the row of the
  hands, at the foot of the sheet, where it covers no note. The staff keeps that row free all the
  time, so nothing moves at the first note; a piece that reaches far down is drawn smaller for it.
  Where the row is too narrow it gives up, in this order: the long sentence, the sentence, the words
  of the secondary button, the single line of the title, the words of the main button. Text grows up
  to 1.3 times there.
- **The same on the other views**: the drum staff of a tablet or a computer has the same row
  (`Refonte-batterie-ouverture-portee-*`). A phone has no room for it under the drum staff, and the full
  page has none at all: there, a bar floats at the very bottom, over the kit
  (`Refonte-batterie-ouverture-portee-*-mobile`) or over the last line of the page
  (`Refonte-ouverture-partition-*`). When the passage to play starts on the line the bar would cover,
  that line heads the page instead.
- **The same on the piano cascade** (`Refonte-ouverture-*`, `Refonte-ouverture-sans-clavier-*`): the same
  opaque bar, at the top of the falling notes. A long first note passes under it, never its name nor the
  keys. The drum cascade and the stage keep their own card.
- **Names on the falling notes** (`Refonte-lecteur-mobile`): on a phone, only the notes being played and
  the next ones are named; larger screens name them all. A note keeps the exact width of its key and its
  name fits inside with a margin, its accidental under the letter when it must; on the narrow black keys
  of a phone every name is read upwards. Once the note goes under
  the line its name stays above it, and leaves whole when there is no more room. A white note partly
  under the black one struck with it carries its name on the part that shows.
- **Piece not on the device, offline**: the page says that a favourite can be played anywhere, since
  favourites are what is kept offline. It then offers up to four
  pieces that open without a network ("Jouables tout de suite", three on a phone): favourites whose
  copy can be read, then the pieces included in the app. The line under a
  title is its best score on this device: "À reprendre à 45 %" below 60 %, the percentage alone from
  there and on a phone. A piece without a score shows its composer, and without any such piece the
  message stands alone; neither case is drawn.
- **Rating details**: ratings given, first ratings and agreement come from what the profile already
  reads.
- **Favourites** stay a mark on a piece. They keep it offline and list it under "Mes partitions"; they
  take no place.

## Help answers

Reference texts in French, approved on 2026-12-26, for the approved layout (drawings 240 and 241). An
answer stays within four lines on tablet and desktop. On a phone, the answers about the three pieces and
about the score keep the shorter wording of their approved drawings; the others use the text below, and
the page scrolls. The drum wording follows the same meaning.

| Question | Answer |
|---|---|
| Pourquoi trois morceaux à la fois ? | Pour avancer vraiment sur chacun. Dès 60 % sur le morceau entier, la place se libère et tu en choisis un autre. Tu peux aussi échanger un morceau quand tu veux : ton score est gardé. |
| Comment est calculé mon score ? | La moitié vient du rythme, 30 % des notes justes et 20 % de leur durée. Une note en trop fait baisser ton score. Avec M'attendre, le rythme est la vitesse à laquelle tu trouves chaque note. |
| À quoi sert « M'attendre » ? | Le morceau s'arrête à chaque note et repart quand tu la joues. C'est idéal pour découvrir. Tu peux libérer une place ainsi, mais pour « Maîtrisé », joue sans M'attendre, à 100 % de la vitesse. |
| Que faire avec mes points ? | Débloquer des sons, ou reprendre une série arrêtée la veille. Les dépenser ne fait pas baisser ton niveau. |
| Comment marchent les classements ? | Tes meilleurs morceaux de la saison comptent, et un morceau difficile rapporte plus. Le piano et la batterie sont séparés. Chaque morceau du catalogue a aussi son classement. |
| Qui peut voir mon profil ? | Personne, tant que tu ne le rends pas public dans les réglages. S'il est public, les autres joueurs connectés voient ton nom et ton activité, et tu peux apparaître dans les classements. |
| Mon clavier n'est pas reconnu (Ma batterie n'est pas reconnue) | Rebranche-le, puis allume-le. S'il n'apparaît pas, ouvre les réglages du morceau, onglet Son, et choisis-le toi-même. Tu peux aussi jouer à l'écran. |
| Où sont gardés mes scores ? | Avec un compte, ils te suivent sur tous tes appareils. Sans compte, ils restent sur cet appareil et disparaissent avec l'app. |

The drum score has no duration: 62,5 % rhythm and 37,5 % right strokes, said as "plus de la moitié"
and "le reste". The answer about the places, and "te suivent sur tous tes appareils", are shown only by
the version that delivers them.

## Changes in flight on the same screens

| Change | State | What the redesign does with it |
|---|---|---|
| `add-practice-focus-controls` | in the app, checks with a drummer left | Kept: kit pieces and "Couper les notes attendues" are drawn as they work. Its tour text is replaced by the new tour. |
| `add-notation-help` | in the app | Kept: long press on a sign. The list of signs and the discovery hint move to the help and the tour. |
| `make-streak-recovery-reachable` | in the app, checks left | Kept: no window at launch, recovery always reachable. The chip becomes the week card, or the flame on a phone. |
| `add-instrument-context` | in the app, one check left | Kept: the switch moves from the home header to the rail, and still never changes what the player opens. |
| `open-app-without-sign-in-wall` | in the app, one check left | Kept: the app opens without an account. `make-music-free` removes its paywall part. |
| `add-offline-score-cache` | in the app, one check left | Extended by `add-music-practice-places` to the places and the last pieces played. |

All six must be archived **before** the changes of the redesign: these write over the same requirements,
and an archive in the wrong order would bring the old text back.

## Usage statistics

Only what helps to judge the redesign, with the existing consent and without any title or name: place
taken, freed and swapped; first note played without opening the settings; passage practised from the
summary; tour finished or left, with the step; help question opened; catalogue filter used; theme
chosen. The existing actions keep their names, so that before and after can be compared. The server
accepts new names without a change.

## Screens without a drawing

None left on the audit's list (2026-12-26). The last ones, drawings 186 to 322, are approved and copied to
`design/music`:

| Theme | Drawings |
|---|---|
| Temporary home: first day with an account, as a guest, offline; pieces played, offline | 291 to 306 |
| Temporary home: one piece without a score, three pieces; drums not connected | 307 to 322 |
| With and without an account: temporary home, invitation, sign-in, guest catalogue, notification, drums offered to a pianist, name | 186 to 197, 287 to 290 |
| Scores and points: offline, empty, one try, many tries, points detail | 198 to 201, 255 to 262 |
| Community rankings: drums, start of a season, past seasons | 206 to 209 |
| Summary: no mistake, normal speed missing, rating given | 249 to 254 |
| Mistake review: wrong note, short note, slow note in wait mode, missed stroke | 221 to 224 |
| Player: guided tour, keyboard, kit and audio output choice | 230 to 239, 282 to 284 |
| Microphone: delay too long, access refused, input choice, wireless headset, measure before free play | 216 to 220 |
| Lessons, signs and help | 210 to 215, 225 to 229, 240, 241 |
| Collections and favourites | 263 to 271 |
| Catalogue: cards without opening notes, report, short messages, licences, proposal, withdrawn piece, too many pieces opened | 202 to 205, 242 to 248, 272 to 274, 285, 286 |
| Sounds: add, rename, delete, propose | 275 to 281 |

Every screen is drawn in both themes since 2026-12-26 (fourth design document). Some values
are examples, not decisions: the headset delay, the share of agreeing ratings, the number of scores
and the list of software licences. The picture of the "image" lesson is a placeholder until the
lesson content review.

The rating deck (scores rated in a row by swiping) gets no drawing: it is removed from the app before
this redesign starts, in a change of its own. Rating a piece after playing it is a different feature
and stays, as the points page says.

Drawn since: sign-in, e-mail account and code (piano page, columns 55 to 59); score import
(columns 60 to 66). The import goes from three steps to two: pick the file, then check, declare
and add on one page. The rights choices and the certification keep their meaning; neither is
pre-selected in the app, whatever the drawing shows. On a phone in landscape, the sign-in form
stays entirely above the on-screen keyboard.

First launch (columns 67 to 73) and forgotten password (columns 74 to 76) are drawn too. The
e-mailed code is a UUID, so both code screens offer a paste action rather than digit boxes.

The piano staff (columns 77 and 78) and the full-score page (79 and 80) are drawn. As today, the
page view has no keyboard and is not offered on a phone. The drums have the same page (drum
columns 39 and 40): no kit, two bars a line, the names of the pieces beside the first line only,
and the count written under the current bar.

Empty, loading, offline and out-of-order states are drawn (columns 81 to 93). They share one
pattern: say what is missing, then offer what can still be played. They assume that the pieces
holding a place are kept on the device.

Lessons (columns 94 to 110) and leaderboards (111 to 117) are drawn. In a lesson the question is
on the paper and the answer below it: keyboard, choices or tap pad. The skip action keeps its
delay. Two details are new: a wrong key is named after the second miss, and a rhythm to redo
shows which tap was missed (the grading already knows it). The image, video, diagram and
single-key steps are drawings 210 to 215.

Mistake review (columns 118 to 120, drums 41) shows one mistake at a time, in words, on the two
bars around it, with previous and next. It can play the run or the score: playing the score is
new. A wrong note, a note released too early and a slow note in wait mode are drawings 221 to 223.

Pieces longer than a page (columns 121 to 123, drums 42) change what the page does today. Today
the page scrolls by one line while the player reads. In the drawing no line moves: a line that
has been played is replaced by the next one not yet shown, on a tinted band marked as what comes
next, and reading goes back to the top after the last line. With a repeat, "next" means next in
playing order. To try on a real tablet before it is kept.

These two sets are approved and copied to `design/music`.

Kit setup (drums 43 to 46) keeps the steps of today's guided pass, on a picture of the kit. A piece
to learn is dashed, a learned one has a check mark, a piece the kit lacks is a plain outline. The
note numbers leave this screen and stay on the live strokes screen. New: a stroke lights its piece
so the player can check the result, and a tap on a row learns that piece alone. The pass still asks
for the pieces of the loaded score, with the same extra zones and auxiliary pads as today. Clearing
the whole kit and clearing one piece have no button in the drawing: "start again" and the row
replace them.

Microphone (columns 124 to 127) stays behind its feature flag, off by default, and is for piano
only. Free play needs a measured delay of 114 ms or less (160 ms window minus 46 ms to confirm a
note); wait mode is always open. "Cancel" during the measure is new. The choice of the input
device and the other outcomes (delay too long, microphone access refused, Bluetooth microphone
refused) are drawings 216 to 220.

These two sets are approved and copied to `design/music`.

Help and signs (columns 128 to 132, drums 47 and 48) replace the text-only help and glossary. Help
is a list of questions that open in place, beside the sign list and the guided tour, which is
still armed for the next opened score. The help answers must describe the three places and the 60 %
threshold, not the rating deck. The sign list draws every sign on a staff, grouped by theme, and
follows the current instrument; the signs of the last groups (clefs and marks, repeats, dynamics)
are drawings 225 to 229. A long press on a sign keeps opening its explanation
over the score. New: the search, hearing a sign, hearing the bar from the explanation, and playback
pausing while the explanation is open. The drums name each piece of the kit and light it on a
picture of the kit. The answer about the score and the search are drawings 240 and 241; the texts
of all the answers are in "Help answers" below.

These drawings are approved and copied to `design/music`.

Streak, badges and points (columns 133 to 144) are approved. The streak window
opens from the week card on the home and from the streak on the profile. It keeps the existing rules:
one missed day, 30 points by default, never a silent debit, and an offer that stays reachable after
"not now". The badge page shows one seal per track, grouped by the six server families, with the
steps of the selected badge beside it. The badge names and thresholds are the server's; the app keeps
no list of its own. The family titles are simplified in the drawing. A new badge or level is
announced over the end-of-piece screen, one at a time, about two seconds after the score appears:
opened at once, the window hides part of the score. The points page answers "how do I earn
points" and lists the latest movements.

The tempo sits under the speed in the player bar and in the passage chooser, and in words in the play
settings; the metronome switch is in the play settings. On the phone, the play settings use smaller
text (15 for the tabs, 13 for the labels, 12 for the choices, 14 for the main button) and a narrower
panel, with touch areas kept at 44. Both are approved. The measure bars at the top of the player stay:
their height is the number of notes in the measure.

Sound pictures are code, not image files: one painter for keyboards and one for kits, each fed by a
small recipe per model (colours, felt strip, second keyboard, number of toms, cymbals). The recipes of
the approved drawings are in `design/music/generator/new.mjs` (`KB` and `KT`). The model travels as a
text key, so an installed app that does not know a new one falls back to the default picture. Guessing
from the name was rejected: names are free text in any language. "Home piano" and "own kit" are for
sounds the player added, as drawn.

On the phone, the home shows the streak and the profile at the top right, for piano and drums: a flame
with the number of days, which opens the streak window and is muted at zero, then the profile. The
week card stays the way in on tablet and desktop. The end-of-piece screens show the points the
current scale really gives: 12 for the first run over 60 % of an intermediate piece, 5 for the
second.

These corrected drawings are approved and copied to `design/music`.

Live notes (piano columns 144 to 147, drums columns 48 to 50) are approved and copied to `design/music`. The screen
still changes nothing in the input path; it only shows what arrives. Piano: the last note by name, on
the staff and on the keys, with its strength in words, then the latest notes. Drums: the piece lights
on the kit; a number changed by the player's setup is marked as such, a piece absent from the piece
being played is greyed, and an unknown pad says that it does not count and leads to the kit setup.
The raw number, strength and channel stay visible in small type, for support. New: a "nothing
received" help, and an unplugged state that offers the on-screen keys or the microphone. Note
releases no longer have rows of their own: a held note is marked "Tenue".

The new first launch is specified in `ask-music-instrument-at-first-launch`.

## Design source

The design document stays the place where drawings are made and approved. The repository copy
under `design/music/` is taken from it after approval, never edited by hand, and records the
approved version. Golden tests keep the built screens stable, but do not prove that they match
a drawing: fonts and rendering differ, so the comparison is made by eye in the pull request.

## Component check

Two tools, because one cannot see both problems:

- **custom_lint rules**, in the job that already runs `custom_lint`: colours, text styles, shapes
  and `styleFrom` written outside the theme and the shared components. Shows up in the editor.
- **A repeated-structure check** over the whole of `lib/`: it compares widget trees by shape,
  ignoring texts, sizes and callbacks, and reports the same shape in two places. A lint rule sees
  one file at a time, so it cannot do this.

The second one is a heuristic: it finds look-alikes, not every duplicate, and may flag chance
resemblances, hence the written exception. Its size threshold is tuned on the existing code before
it blocks anything. Existing findings are recorded as a baseline that can only shrink, and it is
empty at the end of the redesign. Whether the theme could have been enough stays a human judgement
in review; the check only asks the question.

Painters (staff, cascade, kit) are excluded from the styling rule: they take their colours as
parameters.

## Risks / Trade-offs

- **The learning tunnel branch** (`claude/music-learning-tunnel-proposals`, not merged) gives
  the home two doors, Play and Learn, which duplicate the rail. → Decided on 2026-12-23: its
  lessons, daily session and placement live under Path; the doors and the stars are dropped.
  That branch must be reworked before it is merged.
- The hand colours differ per theme. → Contrast is tested against every surface they sit on.
- Italian and Spanish labels are longer than French ones. → Golden images in all four languages
  for the rail and the settings.
- iPadOS 26 ignores the landscape lock, so a tall window is possible. → The rail and the home
  must not overflow there, even if undrawn.

## Lesson content review (after the redesign)

Not part of this change: the redesign keeps the lesson texts as they are. Once it is done, a
separate change reviews every lesson in `backend/content/courses/`, in its four languages,
because some wording is not understandable for a beginner.

Rule to apply: a musical word is explained the first time it appears, or replaced by an everyday
word. Images do not replace the explanation. One instruction says one thing to do.

Starting points, read in the French texts of units 1 to 3 only:

| Lesson | Wording | Problem |
|---|---|---|
| u1-03 | « La clé de sol s'enroule autour de la deuxième ligne et la baptise sol » | An image instead of an explanation; nothing says that lines are counted from the bottom |
| u1-06 | « sol sur la ligne de la clé » | Assumes the learner remembers which line the clef names |
| u2-01 | « Tape sur le pavé » | "Pad" is our word; the redesign shows a "Tape ici" area |
| u2-03 | « toute la mesure à 4/4 » | 4/4 is never explained; the top figure is explained two lessons later, for 3/4 |
| u2-04 | « tape, attends — garde la pulsation pendant les vides » | Several ideas in one instruction |
| u3-02 | « Huit degrés au-dessus du do central », « Grimpe l'arpège » | "Degré" and "arpège" are not explained in the text |
| u3-05 | « c'est une seconde ; sauter une note, c'est une tierce » | "Seconde" can be read as a duration |

To test with someone who has never read music, not only by rereading.
