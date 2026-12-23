# Cymbra Music design

Approved drawings of the Music app, copied from two design documents: "Cymbra Music,
écrans et refonte" (piano and shared screens) and "Cymbra Music, refonte batterie" (drums). Rule: a screen change is drawn and approved there first, then copied here, then built
identically (`openspec/changes/restyle-music-app/specs/music-design-source`).

- `project/*.dc.html`: source of each drawing, one per screen, state, theme and format.
- `approved.json`: approved version of each document, and for each drawing its document, its title, its place
  and its checksum. `superseded_by` marks a drawing replaced by a later one.
- `compare.py`: lists what differs from the documents. Give it the file listing of both.

Do not edit `project/` by hand: change the document, have it approved, copy it again. The music
and icon fonts are served by the document, so the drawings are viewed there; here they are the
reference for positions, sizes, colours and wording.
