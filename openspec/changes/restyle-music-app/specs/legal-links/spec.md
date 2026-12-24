# Spec Delta

## REMOVED Requirements

### Requirement: Legal links reachable from the account menu
**Reason**: The account menu gives way to the settings page, which a guest can open too.
**Migration**: Replaced by "Legal links reachable from the settings".

## ADDED Requirements

### Requirement: Legal links reachable from the settings

The app SHALL expose a Terms of Service entry and a Privacy Policy entry in the About group of the settings page, with or without an account. Tapping an entry SHALL open the resolved URL in an external browser.

#### Scenario: Open Terms from the settings
- **WHEN** a user opens the settings and taps the Terms of Service entry
- **THEN** the app launches the locale-resolved Terms URL in an external browser via the injected launcher

#### Scenario: Open Privacy without an account
- **WHEN** a guest opens the settings and taps the Privacy Policy entry
- **THEN** the app launches the locale-resolved Privacy URL in an external browser via the injected launcher
