# Design

## Context

Design source: the private design document "Cymbra Music, écrans et refonte" (pages "Refonte" and "Refonte batterie"). Piano columns 20 to 33 and 39 to 40, drums columns 1, 5, 12 to 19, 30 and 31.

Each finished run already produces a record with its overall percentage, hands and speed, sent
to the server and stored in `music.play_sessions`. The detailed part, which holds speed and
hands, is pruned after a retention period.

## Goals / Non-Goals

**Goals:** the same places and scores on every device; full use without an account.

**Non-Goals:** paid places; places for lessons; changing how a run is scored.

## Decisions

1. **One light row per finished run**, never pruned: score, way of playing (whole, right hand, left hand,
   part of the kit), normal speed, Wait Mode. The best scores, the number of runs and the last twenty are
   read from these rows, so a resent run changes nothing and pruning the detail loses no score.
   Rejected: a stored total per piece, which a resent run or a piece under two ids would make wrong.
   A run with part of the kit muted is still sent as a practice, for the streak, and now carries its
   score for the piece alone: it never reaches a ranking.
2. **The device decides, the server reconciles.** Bests merge by maximum; tries merge by session
   identifier, then only the last twenty are kept. A place is a dated state of a piece:
   of two changes of the same piece, the latest wins. If two offline
   devices fill places, the three most recently played keep them and the others are set
   aside with their scores.
3. **The places are not enforced by the server.** Refusing to serve a piece would turn a
   practice aid into a paywall.
4. **A place is taken by the first finished or abandoned run, not by opening.** Looking at a
   piece costs nothing. With three places taken, playing a new piece asks which one leaves.
5. **Existing players start with their history.** The record is filled from past sessions;
   the three most recent pieces under 60 % take the places, the rest is set aside. A past session whose
   hand and speed were pruned counts as a whole-piece try and for the 60 % step, never for "Mastered".
6. **Delivered in two parts**: first on the device alone, then with the server record. Until the
   second part, places and scores do not follow the player to another device and are lost when
   the app is removed; the app must not promise otherwise. The change is archived after the second.
   The pieces played, with their whole-piece best and last date, already follow the player:
   `add-music-played-pieces` reads them from the past sessions. The second part extends that call,
   `PlayService.ListPlayedPieces`, with the progress record; it does not declare another one.

7. **Keep what was played, up to 200 pieces** (2026-12-24). Today only favourites are kept, while the
   approved offline drawings say "your pieces stay playable". A published piano score weighs 15 kB on
   average and 59 kB at the 95th percentile, so 200 take about 3 MB. The existing encrypted cache is
   reused. Its orphan sweep, which today deletes everything that is not a favourite, must keep the
   three sets. Rejected: places and favourites only, because "replay when you like" would fail offline.

## Rules decided on 2026-12-23

| Case | Rule | Why |
|---|---|---|
| Wait Mode on | counts for 60 %, not for 90 % | time stops at each note, so normal speed is not really played |
| One hand, or part of the kit | score kept in the history, frees nothing | the piece is not whole |
| Three places taken because of it | the player is told why, and what to do | otherwise the app seems to block new pieces for no reason |

The history therefore keeps the best score **with the part played**. My scores shows the
whole-piece best as the main figure; a one-hand best is labelled as such and never mixed in it.

Wording, French reference: "Main droite : 85 %. Joue avec les deux mains et atteins 60 % pour
libérer la place." Two actions: "Jouer à deux mains" and "Échanger".

## Risks / Trade-offs

- The learning tunnel branch adds stars at 60 / 80 / 95 %. → Decided: one scale, 60 / 90. The
  stars are dropped before that branch is merged.
- A piece removed from the catalogue still has a score. → It stays listed with its title and
  cannot be replayed, on the devices that already have it. The server does not send it to
  another device: it never names a piece the player cannot open (`add-music-played-pieces`).
- 60 % may be too easy or too hard; nobody has measured it. → Read the distribution of existing
  sessions before release, and keep both steps in configuration.
- Same piece in two versions counts as two pieces. Accepted.
