# Drawing generator

Scripts that produce the drawings of `../project`. Working tools, not part of the app or of CI.

- `index.mjs`: writes every drawing. `lib.mjs` holds the helpers, `today.mjs` the current app,
  `new.mjs` the redesign, `data/` the sample values they show.
- `shot.sh`: screenshots of the drawings named on the command line (macOS, Google Chrome).
- `approve.py`: copies approved drawings into `../project` and updates `../approved.json`. It expects
  the files sent to the design documents, their listings and their layout files in the work folder.
- `light.py`: names the drawings of a light run. `CYMBRA_LIGHT=1` makes `new.mjs` draw every dark screen in
  the light theme; use a second work folder for that run.
- `prototype/`: builds the clickable prototype from the drawings, and the scripts that click through it.

Each design document stores its own copy of the music and icon fonts, at its own address. The scripts
write the piano document's addresses: replace them with those found in an existing drum drawing before
sending a drum drawing, or its notes and icons disappear.

Everything is written to a work folder: `.work/` here (ignored by git), or `CYMBRA_DESIGN_WORK`.

```bash
node design/music/generator/index.mjs
```
