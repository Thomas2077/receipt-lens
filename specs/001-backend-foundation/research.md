# Research: Backend Project Foundation

Versions come from web searches on 2026-12-02, partly from third-party sources. Confirm them when
the build first resolves dependencies.

## Build and versions
- **Decision**: Maven wrapper, `spring-boot-starter-parent` 4.2.x, Java release 21.
- **Rationale**: required by the constitution; the parent manages most versions.
- **Alternatives**: Gradle (constitution specifies Maven).

## Starters
- **Decision**: use `spring-boot-starter-webmvc`, the Flyway starter and the per-technology test
  starters.
- **Rationale**: Spring Boot 4 is modular; Flyway is not auto-configured from its jar alone
  ([Spring blog](https://spring.io/blog/2025/10/28/modularizing-spring-boot/)).

## API documentation
- **Decision**: springdoc-openapi 3.2.1, enabled only in the `local` profile.
- **Rationale**: the springdoc FAQ maps Boot 4.2 to 3.2.1 ([FAQ](https://springdoc.org/faq.html)).
- **Alternatives**: hand-written OpenAPI file (drifts from the code).

## Database
- **Decision**: `postgres:18-alpine` for Compose and tests.
- **Rationale**: one version everywhere. Boot does not dictate a server version.
- **Note**: the PostgreSQL 18 image expects its volume at `/var/lib/postgresql`.
- **Alternatives**: H2 for tests (behaves differently from PostgreSQL).

## Authentication
- **Decision**: stateless OAuth2 resource server validating JWTs against a configured public key.
  Locally, each developer generates a key pair kept out of git. Tests generate their own.
- **Rationale**: enforces credentials without choosing an identity provider.
- **Alternatives**: issuer URI (needs a provider now); basic auth (would be thrown away).

## Errors
- **Decision**: Problem Details for all errors, including 401 and 403 raised by security filters.
- **Rationale**: the filters run before controller exception handling, so they need their own
  handlers.

## Configuration and secrets
- **Decision**: environment variables, documented in `.env.example`; `.env` and keys are ignored by
  git. No default for required secrets.

## AI
- **Decision**: import the Spring AI BOM only.
- **Rationale**: the provider is undecided. A provider starter would demand credentials.

## Local Java
- **Finding**: JDK 21 is installed, but Maven currently runs on Java 17.
- **Decision**: the README sets `JAVA_HOME` to JDK 21, and the build fails clearly on older JDKs.

## Coding conventions
- **Decision**: package by feature, constructor injection, records for API payloads.
- **Rationale**: no coding standards were given; these are defaults and can be moved into the
  constitution.
