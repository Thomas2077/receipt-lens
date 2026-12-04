# Tasks: Backend Project Foundation

**Input**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/http-api.md](contracts/http-api.md),
[quickstart.md](quickstart.md)

**Tests**: included, because the spec requires them (User Story 2, FR-005, FR-006).

**Prerequisites**: JDK 21 (`export JAVA_HOME=$(/usr/libexec/java_home -v 21)`) and Docker running.

Java sources are under `ms/src/main/java/com/example/receiptlens/` (`MAIN` below) and tests under
`ms/src/test/java/com/example/receiptlens/` (`TEST` below).

## Phase 1: Setup

- [X] T001 Create `ms/pom.xml`: parent `spring-boot-starter-parent` (latest 4.2.x), Java 21, import
  the Spring AI 2.1.x BOM; starters webmvc, validation, data-jpa, security,
  oauth2-resource-server, actuator, flyway; `flyway-database-postgresql`; PostgreSQL driver;
  springdoc-openapi webmvc UI 3.2.1; test starters, spring-security-test, Testcontainers
  PostgreSQL and JUnit modules; enforcer rule requiring JDK 21+. No AI model provider library.
- [X] T002 Generate the Maven wrapper in `ms/` with `mvn wrapper:wrapper` and delete
  `ms/.gitkeep` (depends on T001)
- [X] T003 [P] Create `ms/.gitignore` ignoring `target/`, `.env`, `*.pem`, `keys/`, IDE files and
  `.DS_Store`
- [X] T004 [P] Create `ms/compose.yaml` with `postgres:18-alpine`, a health check, volume at
  `/var/lib/postgresql`, and credentials read from `.env`
- [X] T005 [P] Create `ms/.env.example` listing database URL, user, password, port, JWT public key
  location and optional `SERVER_PORT`, with no real secrets

## Phase 2: Foundational (blocks all user stories)

- [X] T006 Create `MAIN/ReceiptLensApplication.java`
- [X] T007 Create `ms/src/main/resources/application.yaml`: datasource and JWT public key from
  environment variables with no defaults for required secrets, virtual threads on, JPA
  `ddl-auto: validate`, open-in-view off, port `${SERVER_PORT:8080}`, springdoc disabled
- [X] T008 Create `MAIN/common/security/SecurityConfig.java`: stateless, CSRF disabled,
  `/actuator/health` public, everything else requires a valid JWT with an unexpired `exp`
  (reject tokens without `exp`)
- [X] T009 Create `TEST/support/IntegrationTestBase.java`: Testcontainers `postgres:18-alpine`
  wired as the datasource, a key pair generated at test time, and a helper that signs tokens

**Checkpoint**: the project compiles.

## Phase 3: User Story 1 - Run from a fresh checkout (P1) 🎯 MVP

**Goal**: start the backend and database and confirm health.

**Independent test**: quickstart checks 1, 2 and 6.

- [ ] T010 [P] [US1] Write `TEST/HealthIT.java`: 200 `UP` without a token and no component details;
  503 when the database is unreachable
- [ ] T011 [P] [US1] Write `TEST/MigrationIT.java`: migration V1 is recorded in
  `flyway_schema_history` on an empty database
- [X] T012 [P] [US1] Create comment-only `ms/src/main/resources/db/migration/V1__baseline.sql`
- [ ] T013 [US1] Configure health in `ms/src/main/resources/application.yaml`: expose only
  `health`, include the database indicator, never show details
- [X] T014 [US1] Write `ms/README.md`: prerequisites, `JAVA_HOME`, copying `.env.example`,
  generating an RSA key pair with OpenSSL into `ms/keys/`, Compose, run command, changing the port

**Checkpoint**: the backend runs and reports health.

## Phase 4: User Story 2 - Verify with automated tests (P2)

**Goal**: one command verifies everything.

**Independent test**: quickstart check 5.

- [ ] T015 [US2] Configure surefire and failsafe in `ms/pom.xml` so `./mvnw verify` runs both
  `*Test` and `*IT` classes (the `*IT` tests above must not be silently skipped)
- [ ] T016 [US2] Add the test command, Docker requirement and "no AI credentials needed" to
  `ms/README.md`

**Checkpoint**: `./mvnw verify` passes with no AI credentials.

## Phase 5: User Story 3 - Shared conventions (P3)

**Goal**: access protection, Problem Details errors and API documentation.

**Independent test**: quickstart checks 3 and 4 plus the tests below.

- [ ] T017 [P] [US3] Write `TEST/SecurityIT.java`: no token, wrong signature, expired token and
  missing `exp` give 401; a valid token is not refused; 401 body is Problem Details
- [ ] T018 [P] [US3] Write `TEST/ErrorHandlingIT.java` with a test-only controller: validation
  failure, unknown path and unexpected exception match `contracts/http-api.md` and leak no
  internals
- [ ] T019 [P] [US3] Write `TEST/ApiDocsIT.java`: docs are public in profile `local`; without it
  they are not served anonymously
- [ ] T020 [US3] Create `MAIN/common/error/GlobalExceptionHandler.java` returning Problem Details,
  with an `errors` list for validation failures
- [ ] T021 [US3] Create `MAIN/common/security/ProblemDetailSecurityHandlers.java` for 401 and 403
  and wire it into `MAIN/common/security/SecurityConfig.java`
- [ ] T022 [US3] Create `ms/src/main/resources/application-local.yaml` enabling springdoc, and
  permit the docs paths in `MAIN/common/security/SecurityConfig.java` only for profile `local`
- [ ] T023 [US3] Create `MAIN/common/openapi/OpenApiConfig.java` declaring the title and bearer
  scheme

**Checkpoint**: all stories work.

## Phase 6: Polish

- [ ] T024 Check logging configuration in `ms/src/main/resources/application*.yaml` so tokens and
  request bodies are never logged
- [ ] T025 Run every check in [quickstart.md](quickstart.md), record the `./mvnw verify` duration,
  and confirm no secrets are tracked by git

## Dependencies

- Setup → Foundational → US1 → US2 → US3 → Polish.
- US2 builds on the tests from US1. US3 needs only the Foundational phase and T015.

## Parallel opportunities

- Setup: T003, T004, T005
- US1: T010, T011, T012
- US3: T017, T018, T019

## Implementation strategy

Deliver Setup, Foundational and US1 first and validate that the backend runs. Until T015, run the
integration tests explicitly. Then add US2 and US3, validating at each checkpoint.
