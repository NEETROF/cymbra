# Design: restyle the Music page

## Context

The site has one dark look, held by `global.css` variables and the layout `Base.astro`. The
redesigned app has its own colours and fonts, in two themes.

## Goals / Non-Goals

**Goals:** the page as drawn, in four languages, light and dark; no change to any other page.
**Non-Goals:** the help and legal pages that still name the former subscription (next change), the
site's home, Lingua, the account page.

## Decisions

- **D1. A theme on the layout, not a second layout.** `Base.astro` takes `theme="music"`, a class on
  the `<body>`; `music.css` overrides the variables and the header under that class. A second
  layout would copy the head (addresses, share preview) that post-build tests check.
- **D2. One component, one text table.** `MusicPage.astro` and `music-text.ts`, as the Lingua page.
  The four routes only name their language, so they cannot drift apart.
- **D3. Two captures per picture.** An iPad capture is unreadable at 350 px wide: under 820 px the
  `<picture>` serves the iPhone's.
- **D4. The Linux steps in a `<details>`.** They are in the page without scripts, and a visitor on a
  phone does not scroll through them. The account page keeps them open.
- **D5. Fonts served by the site.** Cut to the characters of the four languages, with every
  OpenType feature: the headings use alternates that a plain subset drops.

## Risks / Trade-offs

- The captures stay light in dark mode: the store captures exist in light only.
