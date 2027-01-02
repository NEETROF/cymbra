# Spec Delta

## REMOVED Requirements

### Requirement: Channel-aware purchase entry per platform

**Reason**: Nothing is for sale any more (`music-free-offer`).
**Migration**: None. The server answers installed versions that nothing can be bought.

### Requirement: Locked surfaces upsell in place, plan status lives in account settings

**Reason**: Nothing is locked behind a plan, and the app has no plan screen.
**Migration**: A running subscription is managed on the store's page or from the site's account page (`music-free-offer`).

### Requirement: Trial testers see their trial end and can still subscribe; betas are listed

**Reason**: Nothing is for sale any more (`music-free-offer`).
**Migration**: The site's account page shows the trial end and lists the betas.

### Requirement: Restore purchases and refresh are always reachable

**Reason**: The app sells nothing, so it has nothing to restore.
**Migration**: The server keeps the plan sync that installed versions call.

### Requirement: Plan-only downloads are purged at the next connection after the plan lapses

**Reason**: No download depends on a plan.
**Migration**: Downloads stay on the device (`music-free-offer`).
