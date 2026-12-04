<!--
Sync Impact Report
- Version change: 1.0.0 → 1.1.0 (new section, materially expanded guidance)
- Principles modified: none
- Added: Technology Standards (layout, backend, iOS, security and privacy)
- Removed: none
- Follow-up: AI model provider, sign-in method, image storage, hosting and data retention undecided.
-->

# Receipt Lens Constitution

## Core Principles

### I. Money Accuracy
- Amounts MUST be stored and calculated as integer yen, never floating point.
- Every receipt MUST record whether the sum of its items matches the printed total. A mismatch
  MUST be shown to the user and MUST NOT be silently corrected.
- Totals, budget, percentage and price-comparison calculations MUST have automated tests.

Rationale: a spending tracker is useless if its numbers cannot be trusted.

### II. User Confirms AI Output
- Recognition results MUST be reviewable and editable by the user.
- Each recognized item MUST carry a confidence indicator; uncertain items MUST be visibly marked.
- The original receipt image and the original Japanese item name MUST be preserved alongside the
  Chinese translation.
- User corrections MUST NOT be overwritten by later automated processing.

Rationale: recognition and translation will sometimes be wrong.

### III. Price-History-Ready Data
- The data model MUST give each product a stable ID that merges the same item across receipts.
- Price history MUST record product ID, store, date and price.
- The data model MUST cover every field shown in the approved designs from the start.

Rationale: price tracking and store comparison set this app apart and depend on clean history.

### IV. Grounded AI Assistant
- Every figure the assistant states MUST come from a query tool run on the user's stored data.
- The assistant MUST say when data is missing or insufficient instead of estimating silently.

Rationale: a fluent but invented number is worse than no answer.

### V. Consistent, Accessible Design
- UI MUST follow the "Receipt Minimal" design specification, including its color tokens and a
  single accent color.
- Chinese text MUST use Noto Sans SC; amounts and numbers MUST use IBM Plex Mono.
- Tappable areas MUST be at least 44×44px. Icons MUST be line style, not emoji.

Rationale: aligned figures and predictable controls make receipts quick to check.

## Product Constraints

- The user interface language is Chinese; receipts are Japanese and amounts are in yen.
- The reference screen size is 390×844 (iPhone).
- `doc/requirement/` is the source of truth for UI requirements. Sample amounts and stores in the
  designs are illustrative and MUST NOT be hard-coded.
- Open questions MUST be resolved in the relevant feature spec before implementation: whether
  categories are fixed or user-defined, and the content of the 明细 (details) page.

## Technology Standards

Repository layout: the backend lives in `ms/`, the iOS app in `cli/`.

### Backend (`ms/`)

- JDK 21 (LTS) and Spring Boot 4.2.x, the latest line as of 2026-12-02. Stay on its latest patch.
- Maven with the wrapper committed. Versions MUST come from the Spring Boot parent and BOMs unless
  a library is not managed by them.
- Starters: Web MVC, Validation, Data JPA, Security (including OAuth2 resource server), Actuator.
- Data: PostgreSQL, with every schema change made through Flyway migrations.
- AI: Spring AI 2.1.x for receipt recognition, translation and assistant tool calling. The model
  provider MUST be replaceable through configuration.
- API: REST with JSON under `/api/v1`, documented with OpenAPI (springdoc). Errors MUST use
  Problem Details (RFC 9457).
- Concurrency: virtual threads enabled.
- Testing: JUnit, AssertJ, Spring Boot Test and Testcontainers (PostgreSQL). Automated tests
  MUST NOT call a live AI model.
- Local development: Docker Compose for PostgreSQL.

### iOS app (`cli/`)

- Swift 6 and SwiftUI, minimum iOS 18.
- `async`/`await` with URLSession for networking; Swift Charts for charts; VisionKit document
  camera for receipt capture; Keychain for tokens.
- Swift Package Manager for dependencies; Swift Testing for unit tests, XCTest for UI tests.

### Security and Privacy

- AI provider keys and other secrets MUST stay on the server side and out of the repository.
- All traffic outside local development MUST use HTTPS.
- Users MUST only be able to access their own receipts and images.
- Logs MUST NOT contain receipt images, receipt contents or tokens.

## Development Workflow and Quality Gates

- Features MUST proceed through specify, plan and tasks before implementation.
- Each plan MUST include a check against these principles and justify any exception.
- A feature is complete only when its tests pass and its screens match the design specification.

## Governance

This constitution takes precedence over other project practices.

- Amendments MUST be made in this file, with the reason and any needed migration recorded.
- Versioning is semantic: MAJOR for removed or redefined principles, MINOR for new or materially
  expanded guidance, PATCH for clarifications.
- Every plan and code review MUST verify compliance.

**Version**: 1.1.0 | **Ratified**: 2026-12-02 | **Last Amended**: 2026-12-02
