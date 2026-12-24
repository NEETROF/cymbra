# Shared timeline fixtures

The playback timeline is derived twice: by `playback::schedule` (back office, audio
previews) and by the app's `notationToTimedNotes`. Both are tested on these files and
must give the same times.

| File | What it is |
|---|---|
| `<name>.musicxml` | the score |
| `<name>.expected.json` | the times worked out **by hand** from the score — never pasted from an engine |
| `<name>.document.json` | the score as the engine parses it, for the app's tests, which run without the native library |

`expected.json` lists `notes` as `[midi, onset_ms, duration_ms]` in playing order.
`beatsMs` is checked by the app only (the shared engine publishes no beats), to 1/1000 ms.
`single-tempo` holds the times given before tempo changes were followed.

Pitched ties are left out on purpose: the app merges them into one note, the shared
engine keeps one note per written note.

After changing a score or the notation model, rewrite the `document.json` files:

```bash
UPDATE_TEMPO_FIXTURES=1 cargo test -p cymbra-musicxml-core --features serde --test tempo_fixtures
```
