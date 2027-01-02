# Spec Delta

## ADDED Requirements

### Requirement: The Music page wears the app's look
The Music page SHALL use the colours and typefaces of the Cymbra Music app, in the site's current look, light or dark, and SHALL match its approved drawing. No other page of the site SHALL take these colours and typefaces.

#### Scenario: Dark look
- **WHEN** a visitor whose site is dark opens `/music`
- **THEN** the page is dark, in the app's dark colours

#### Scenario: Another page
- **WHEN** a visitor goes from the Music page to the site's home
- **THEN** the home keeps the site's own colours and typefaces

## MODIFIED Requirements

### Requirement: The Music page shows real screenshots in its language
The Music page SHALL show screenshots of the app beside the text they illustrate, with the app's interface in the page's language (French, English, Spanish, Italian). Every screenshot SHALL be a copy of a store capture produced by the capture harness, never an image edited or taken by hand: the tablet's on a wide window, the phone's on a narrow one. Each SHALL carry alternative text in the page's language. Screenshots SHALL not delay the page's first render.

#### Scenario: Spanish page
- **WHEN** a visitor opens `/es/music`
- **THEN** the page shows the app with its interface in Spanish, each image described in Spanish

#### Scenario: On a phone
- **WHEN** a visitor opens the page on a window of 820 px or less
- **THEN** the screenshots are those of the app on a phone

#### Scenario: Captures regenerated, site not updated
- **WHEN** the store captures are regenerated and a screenshot on the site no longer matches its source capture
- **THEN** the site check fails, naming the image that drifted

#### Scenario: Missing alternative text
- **WHEN** a screenshot is added without alternative text in one of the page's languages
- **THEN** the site check fails
