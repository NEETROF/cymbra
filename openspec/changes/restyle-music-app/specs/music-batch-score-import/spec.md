# Spec Delta

## ADDED Requirements

### Requirement: The files of a batch are listed and can be taken out
Before the run, the app SHALL list the selected files under the title each one carries, or its file name
when it has none, and let the player take any of them out. Taking out the last one SHALL lead back to
picking files.

#### Scenario: A file is taken out
- **WHEN** the player removes one of five files, then starts
- **THEN** four files are sent, and the removed one is not

#### Scenario: Every file is taken out
- **WHEN** the player removes the last file
- **THEN** the app returns to the page where files are picked
