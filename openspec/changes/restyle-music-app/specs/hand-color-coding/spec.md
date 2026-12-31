# Spec Delta

## MODIFIED Requirements

### Requirement: Hand Colour Convention

The player SHALL use a fixed two-colour convention to tell the hands apart: the
right hand (staff 1) SHALL be drawn in a cool **blue** and the left hand (staff
2 and above) in a warm **amber**. These hand colours SHALL be visually distinct
from the "correct" state (green) and the "extra key pressed" state (pink) used
by the feedback. That pink SHALL be the same in the dark and the light theme.

#### Scenario: Right and left hands use distinct colours
- **WHEN** a right-hand note and a left-hand note are shown together
- **THEN** the right-hand note is blue and the left-hand note is amber

#### Scenario: Hand colours differ from the feedback states
- **WHEN** the hand colours are shown alongside the correct/pressed feedback
- **THEN** blue and amber are distinct from the green "correct" and pink
  "pressed" colours

#### Scenario: Hands and feet are distinguished on a single-staff drum part
- **WHEN** a percussion score shows a hand-struck and a foot-struck note together
- **THEN** the hand-struck note is blue and the foot-struck one amber, although
  both are on the same staff

#### Scenario: A single-voice drum file still splits hands from feet
- **WHEN** a percussion score is written in a single voice, kick included
- **THEN** the kick classifies as feet by its General MIDI number and its bar is
  amber, while the hand-struck notes stay blue

#### Scenario: A key still held while the next one is asked
- **WHEN** the player holds a key that is no longer expected, while a right-hand note is
- **THEN** the held key is pink and the key to press is blue, in both themes

## ADDED Requirements

### Requirement: Hands and feet of a drum part
In a **percussion** score the same two colours SHALL tell **hands from feet**, by the note's
**voice** and not by its staff: in two voices, voice 1 (stems up) is the hands and voice 2 the
feet. In a **single-voice** file the General MIDI number SHALL decide: the kick (35 and 36) and
the pedal hi-hat (44) are feet, everything else is hands. Hands are blue, feet amber. Every
capability that needs this split SHALL refer to this rule.

#### Scenario: A pedal hi-hat in a single voice
- **WHEN** a single-voice drum part holds a pedal hi-hat and a snare
- **THEN** the pedal hi-hat is amber and the snare blue
