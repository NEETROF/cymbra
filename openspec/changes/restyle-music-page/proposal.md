# Proposal: restyle the Music page of cymbra.app

## Why

The redesigned Cymbra Music no longer looks like the page that presents it: the page is dark, its
captures and video show the former app, and its text lists features the app has since changed.

## What Changes

- The Music page (`/music`, `/en/music`, `/es/music`, `/it/music`) follows the approved drawing
  (`design/site/music/`): the app's light and dark colours, its two typefaces, a first bar stopped
  on the note the app waits for, and a text written for the new app.
- Its captures are the new store captures: the iPad's on a wide window, the iPhone's on a narrow one.
- Its video shows the new app, and its share preview takes the same look.
- Windows and Linux stand beside the two stores; the Linux steps are folded behind « How to ».
- The other pages of the site keep their look.
- Online with the redesigned app, not before.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `site-music-page`: the gallery becomes captures beside the text they illustrate; the page's look.
- `site-music-downloads`: on the Music page, the Linux release and steps are folded.

## Impact

- `apps/site` only, plus the videos of `apps/music/store/video/`. No backend change.
- Both capabilities come from changes not archived yet (`add-site-music-showcase`,
  `add-music-download-page`): this change is archived after them.
