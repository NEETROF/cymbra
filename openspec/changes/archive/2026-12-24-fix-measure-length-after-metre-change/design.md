## Context

`attributes.time` is overwritten by each `<time>` element, so it ends as the last
one. `schedule` (Rust) and `notationToTimedNotes` (Dart) both size every bar with it.

## Decisions

- **Record the metre on each measure**, exactly like `key_fifths`. A list of
  changes would make every consumer replay it.
- **Leave `attributes.time` as it is.** The crawler stores it as the catalogue's
  time signature; changing its meaning would need a backfill. Screens that show the
  opening metre read the first measure instead.
- **Keep the content as a floor.** A bar whose notes run past its signature keeps
  its content, as today.
- **Carry `measureTimes` beside `measureStartMs`** in the app, so the metronome and
  the staff head look it up by played bar, repeats included.

## Risks / Trade-offs

- A bar marked shorter than its signature (a pickup) still lasts a full bar. Fixing
  it also needs the metronome to count from the end of the bar, so it is left out.
- Scores and best results on affected pieces were earned on a longer timeline. The
  notes and their order do not change.
