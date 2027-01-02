# site-theme Specification

## Purpose
TBD - created by archiving change add-site-theme-switch. Update Purpose after archive.
## Requirements
### Requirement: Every page follows one look, light or dark
Every page of the site SHALL exist in a light and a dark look, and all pages SHALL use the same one: the visitor's choice when there is one, otherwise the one the device asks for. The look SHALL be set before the page is first painted.

#### Scenario: No choice made
- **WHEN** a visitor whose device asks for light opens the home, then the Music page
- **THEN** both are light

### Requirement: A header button switches the look
The header of every page SHALL carry a button, named in the page's language, that switches between light and dark. The choice SHALL be kept on the device only and apply to every page opened afterwards.

#### Scenario: Choice kept
- **WHEN** a visitor presses the button on the Lingua page, then opens the Music page
- **THEN** the Music page wears the chosen look, whatever the device asks

#### Scenario: Browser that keeps nothing
- **WHEN** the browser refuses to keep the choice
- **THEN** the page still switches

