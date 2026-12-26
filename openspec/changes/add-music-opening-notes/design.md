# Design

## Context

Facets are derived in one place from the parsed score (`ScoreFacets` in
`crates/musicxml-core/src/meta.rs`) and stored on catalogue and user scores. The instrument facet
already needed a pass over the stored files (`backfill-instruments`): dry run by default,
idempotent, resumable. This change follows both patterns.

The drawings show a treble staff with about three bars for the piano, and one bar for the drums.
Their notes were typed by hand in the drawing script.

## Goals / Non-Goals

**Goals:** true notes on every card, on a phone as on a desktop, without opening the file.

**Non-Goals:** a full engraving of the bars; both hands; hearing the opening (the audio extract
exists already).

## Decisions

1. **Store notes, not a picture.** The app draws them in the theme's colours at any size, and
   the data stays small.
2. **Compact, versioned text**: clef, key, time signature, then for each event its written
   position, accidental, duration, dots and rests, with bar lines. The app ignores a version it
   does not know and shows the plain card. The grammar is documented in
   `crates/musicxml-core/src/opening.rs`.
3. **What is kept.** Piano: the upper staff of the first bars, the top note of a chord. Drums: the
   first bar with both voices. At most three bars and 24 events, cut at a bar line; when the first
   bar alone is longer, it is cut at a beat.
4. **No silence before the first note.** Empty bars are skipped, and so are the rests before the
   first note of the bar where the piece starts: a card never opens on rests. That first bar may
   then be shorter than the metre says. Both drum voices start on the first hit of either. Rests
   after the first note are kept. An opening whose first notes are only in the left hand uses the lower staff
   with its own clef.
5. **Sent with the lists**, not on request: a card that waits for its notes would flicker. The size
   limit keeps a page of results light; measure it before release.
6. **Works for every piece in a list**, including one the player may not open yet: a few notes are
   no substitute for the score.
7. **One line, as on the page.** The highest voice of the staff is kept; another voice only fills
   its silences. Accidentals are worked out from the notes kept, since the printed one may sit on
   a note left out. Grace notes are left out.
8. **Nothing rather than a wrong opening.** A note value that cannot be engraved, or a third drum
   voice, gives no summary. The summary also stops where the key or the metre changes.

## Risks / Trade-offs

- A reduced melody can look odd on dense piano writing. → Look at a sample of about fifty real
  catalogue scores, piano and drums, before fixing the limits of decision 3.
- Older installed apps ignore the new field. No effect on them.
- A page of plain cards must still look finished. → Drawn and approved (drawings 202 to 205).
