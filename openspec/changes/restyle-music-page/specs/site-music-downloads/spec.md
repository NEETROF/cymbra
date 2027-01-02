# Spec Delta

## MODIFIED Requirements

### Requirement: The Music page offers the latest Linux AppImage
The Music page SHALL present Linux beside the other systems, with a download button and, one click away, the latest version, its release date, size and SHA-256. They SHALL come from the backend's public latest-release view when the page loads, so that a new release appears without redeploying the site. When the visitor's system can be told, its button SHALL be highlighted; the others SHALL remain visible.

#### Scenario: A release is available
- **WHEN** a visitor opens the Music page and the backend describes a latest release with a Linux target
- **THEN** the download button leads to that AppImage, and « How to » shows its version, date, size and SHA-256

#### Scenario: A new release is ingested
- **WHEN** a release is ingested after the site was last deployed
- **THEN** the next page load offers the new version without any site deployment

#### Scenario: No Linux target
- **WHEN** the latest release carries no Linux target
- **THEN** the page says the Linux build is not available yet, and offers no download button

#### Scenario: Nothing known of the latest release
- **WHEN** the view is unreachable, answers "no content", or the page's scripts do not run
- **THEN** the download button leads to the releases page, with no error message

### Requirement: Install guidance per platform
Each system SHALL state, in the page's language, what installing its build involves. For Windows: that it goes through the Microsoft Store. For Linux: that the AppImage is one file, how to allow it to run, where to keep it so that it updates itself, that it needs FUSE, and how to add it to the application menu. On the Music page the Linux steps SHALL be one click away and present without scripts; on the account page they SHALL be visible. No guidance SHALL suggest disabling a system security feature.

#### Scenario: Windows
- **WHEN** a visitor reads the Windows part
- **THEN** it says the app installs through the Microsoft Store

#### Scenario: Linux on the Music page
- **WHEN** a visitor opens « How to » under Linux
- **THEN** it explains making the AppImage executable, keeping it in a folder the user can write to, FUSE and the menu, and links the tarball on that version's release page

#### Scenario: Never a security bypass
- **WHEN** any guidance is read in any locale
- **THEN** it SHALL NOT instruct the visitor to turn off Smart App Control, SmartScreen or any other protection
