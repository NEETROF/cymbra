# Spec Delta

## Purpose

The Music app looks the same everywhere, in a dark and a light theme that both stay legible.

## ADDED Requirements

### Requirement: The app has a dark and a light theme
The app SHALL offer a dark theme, a light theme and a "follow the device" choice, which SHALL
be the default. The choice SHALL be remembered on the device and SHALL apply at once, without
a restart and without interrupting a piece being played.

#### Scenario: Following the device
- **WHEN** the player never chose a theme and the device switches to light
- **THEN** the app switches to light

#### Scenario: A manual choice wins
- **WHEN** the player chose the dark theme and the device is in light mode
- **THEN** the app stays dark, including after a restart

#### Scenario: Changing during a piece
- **WHEN** the theme changes while a piece is playing
- **THEN** the piece goes on from the same position with the new colours

### Requirement: Every screen follows the chosen theme
Every screen, dialog and play view SHALL follow the chosen theme. The notation theme setting
SHALL keep its own value.

#### Scenario: A secondary screen in light
- **WHEN** the light theme is active and the player opens the help, an account screen or a lesson
- **THEN** that screen is shown in the light theme

### Requirement: Both themes stay legible
In both themes, text SHALL have a contrast of at least 4.5:1 against its background, and
controls and the hand colours at least 3:1. The two hands SHALL never be told apart by a
success or error colour.

#### Scenario: Contrast is verified
- **WHEN** the theme colours are checked against the surfaces they are used on
- **THEN** every text pair reaches 4.5:1 and every control or hand pair reaches 3:1

### Requirement: Larger device text does not hide content
With the device text size raised to 130 %, screens SHALL remain usable: no action SHALL become
unreachable and no text SHALL be drawn over another.

#### Scenario: Larger text on a phone
- **WHEN** the device text size is 130 % on the smallest supported phone
- **THEN** every action of the home, the catalogue and the settings can still be reached
