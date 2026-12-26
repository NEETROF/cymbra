# Spec Delta

## REMOVED Requirements

### Requirement: Web checkout through a Merchant-of-Record, identifiers only

**Reason**: Nothing is for sale on the web any more.
**Migration**: Checkout requests are refused. The portal and the rule on stored data move to "A web subscription stays managed by its Merchant-of-Record".

## ADDED Requirements

### Requirement: A web subscription stays managed by its Merchant-of-Record

The backend SHALL create no checkout session. Managing a running web subscription SHALL open the
provider's hosted portal. Cymbra MUST NOT collect or store card data, addresses, tax identifiers or
invoices; the backend SHALL keep only the provider customer and subscription identifiers.

#### Scenario: A checkout is requested

- **WHEN** a client asks for a web checkout
- **THEN** the request is refused and the provider is not called

#### Scenario: Manage opens the provider portal

- **WHEN** a web subscriber activates "manage subscription"
- **THEN** a provider-hosted portal URL fetched at request time is opened

#### Scenario: No billing personal data on Cymbra's side

- **WHEN** the web adapter's storage is inspected
- **THEN** it holds provider identifiers and event payload references only
