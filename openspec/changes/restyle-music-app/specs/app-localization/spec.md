# Spec Delta

## REMOVED Requirements

### Requirement: In-App Language Selection
**Reason**: The settings drawer and its flags give way to the settings page, with languages by name.
**Migration**: Replaced by "Language chosen in the settings page"; the saved choice is kept.

## ADDED Requirements

### Requirement: Language chosen in the settings page

The app SHALL let the user choose the interface language from the Appearance group of the
settings page, with or without an account. The four supported languages SHALL all be visible,
each written in its own language (English, Français, Español, Italiano), with the active one
marked by more than its colour. Each choice SHALL carry an accessible label. The language list
SHALL be exposed through app state so the selection can be driven and observed.

#### Scenario: The settings list the supported languages
- **WHEN** the user opens the Appearance group of the settings
- **THEN** it shows the four supported languages by name, with the active one marked

#### Scenario: User selects a language
- **WHEN** the user taps a language other than the active one
- **THEN** that language becomes the active language
