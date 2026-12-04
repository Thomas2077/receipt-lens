# Feature Specification: Backend Project Foundation

**Feature Branch**: `001-backend-foundation`

**Created**: 2026-12-02

**Status**: Draft

**Input**: User description: "@ms So I'm going to initialize this project. Please initialize this project to specify to do specify. According to my constitution."

## User Scenarios & Testing *(mandatory)*

The users of this feature are the developers who will build Receipt Lens features on the backend.
It delivers no end-user functionality.

### User Story 1 - Run the backend from a fresh checkout (Priority: P1)

A developer clones the repository, follows short instructions and has the backend running with its
local database, and can confirm that it is healthy.

**Why this priority**: no feature can be built until the project runs.

**Independent Test**: on a machine with only the documented prerequisites, follow the instructions
and query the health status.

**Acceptance Scenarios**:

1. **Given** a fresh checkout and the prerequisites, **When** the developer follows the startup
   instructions, **Then** the backend starts and reports itself healthy.
2. **Given** an empty database, **When** the backend starts, **Then** the database structure is
   brought up to date automatically.
3. **Given** the database is unavailable, **When** health is checked, **Then** the backend does not
   report itself healthy.

---

### User Story 2 - Verify changes with automated tests (Priority: P2)

A developer runs one command that checks the whole backend, including behavior that depends on the
database.

**Why this priority**: the constitution requires tests to pass before a feature is complete.

**Independent Test**: run the test command on a fresh checkout without any AI provider credentials.

**Acceptance Scenarios**:

1. **Given** a fresh checkout, **When** the developer runs the test command, **Then** all tests run
   against a disposable database and report a clear pass or fail.
2. **Given** no AI provider credentials, **When** the tests run, **Then** they pass without calling
   a live AI model.

---

### User Story 3 - Build new features on shared conventions (Priority: P3)

A developer adding a feature gets access protection, consistent error responses and API
documentation without setting them up again.

**Why this priority**: shared conventions prevent features from diverging, but need a running
project first.

**Independent Test**: send requests with and without valid credentials, send an invalid request,
and open the API documentation.

**Acceptance Scenarios**:

1. **Given** a protected operation, **When** it is called without valid credentials, **Then** the
   request is refused.
2. **Given** an invalid request, **When** it is processed, **Then** the response uses the standard
   error format and exposes no internal details.
3. **Given** the backend is running locally, **When** the developer opens the API documentation,
   **Then** the available operations are listed.

### Edge Cases

- A required setting or secret is missing: startup fails with a message naming it. AI provider
  credentials are not required until a feature uses AI.
- A database structure change fails or an applied one was altered: startup stops.
- The default local port is already in use: the developer can configure another.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The backend project MUST live in `ms/` and follow the Technology Standards of
  constitution version 1.1.0.
- **FR-002**: Developers MUST be able to start the backend and its local database by following
  written instructions in `ms/`.
- **FR-003**: The backend MUST expose a health status that reflects database availability.
- **FR-004**: Database structure changes MUST be versioned and applied automatically at startup.
- **FR-005**: A single command MUST build the project and run all tests.
- **FR-006**: Tests MUST use a disposable database and MUST NOT call a live AI model.
- **FR-007**: All operations except health status and local API documentation MUST require valid
  credentials.
- **FR-008**: Error responses MUST use the standard format named in the constitution and MUST NOT
  expose internal details.
- **FR-009**: API documentation MUST be generated from the running backend.
- **FR-010**: Secrets MUST be supplied from outside the repository.
- **FR-011**: Logs MUST NOT contain receipt images, receipt contents or tokens.
- **FR-012**: The AI model provider MUST be selectable through configuration.
- **FR-013**: The foundation MUST NOT include receipt, price, budget or assistant features.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A developer with the prerequisites installed gets a healthy backend within
  15 minutes of cloning.
- **SC-002**: One command verifies the project, with 100% of tests passing on a fresh checkout.
- **SC-003**: The full verification finishes within 5 minutes after dependencies are downloaded.
- **SC-004**: 100% of protected operations refuse requests that lack valid credentials.
- **SC-005**: No secrets are present in the repository.

## Assumptions

- Scope is the backend only; the iOS app in `cli/` will be a separate feature.
- The sign-in method and identity provider are undecided. This feature enforces that credentials
  are required and verifies it with test credentials; user sign-in is a later feature.
- The AI model provider is undecided, so no AI behavior is built here.
- Image storage, hosting, deployment and data retention are out of scope.
- Developers can run local containers for the database.
- Technology choices are not repeated here; the constitution is their source.
