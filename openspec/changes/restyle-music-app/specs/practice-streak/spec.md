# Spec Delta

## ADDED Requirements

### Requirement: The streak is reached from the home and from the profile
In the redesigned app, the streak window SHALL open from the week card of the home on tablet and
desktop, from the flame at the top of the home on a phone, and from the streak on the profile. At zero
the flame SHALL stay visible, muted. The window SHALL offer the recovery whenever the server allows it,
with its cost and an explicit confirmation.

#### Scenario: Phone
- **WHEN** the player taps the flame on the home
- **THEN** the streak window opens

#### Scenario: A streak that can be saved
- **WHEN** the streak was broken yesterday and the player opens the week card
- **THEN** the window offers to recover it, with the cost and the points left

### Requirement: The reminder of a streak covers no piece
The reminder of a streak at risk SHALL be on the home alone, at the top, on the line of the title. It
SHALL cover no card, and on a phone it covers the title until it is closed.

#### Scenario: Reading the home with the reminder
- **WHEN** the home opens on a streak at risk
- **THEN** the reminder is on the title line and every piece can be seen and played

#### Scenario: Elsewhere in the app
- **WHEN** the player opens the catalogue with a streak at risk
- **THEN** no reminder is shown there

### Requirement: A broken streak is announced without blocking
When the app opens on a streak that can be recovered, the home SHALL show one banner, in the same place
as the reminder of a streak at risk, that leads to the streak window. Closing it SHALL silence it for
that break only, and the recovery SHALL stay reachable from the home.

#### Scenario: Closing the banner
- **WHEN** the player closes the banner and opens the week card
- **THEN** the recovery is still offered

#### Scenario: Playing first
- **WHEN** the player plays a piece without recovering the streak
- **THEN** the banner disappears and the streak starts again from one
