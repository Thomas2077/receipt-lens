# Implementation Plan: Backend Project Foundation

**Branch**: `001-backend-foundation` | **Date**: 2026-12-02 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/001-backend-foundation/spec.md`

## Summary

Create a runnable, tested Spring Boot service in `ms/` with a PostgreSQL database, versioned
migrations, a health check, token-protected endpoints, Problem Details errors and generated API
documentation. It contains no business features. Decisions are explained in
[research.md](research.md).

## Technical Context

**Language/Version**: Java 21

**Primary Dependencies**: Spring Boot 4.2.x (Web MVC, Validation, Data JPA, Security, OAuth2
resource server, Actuator, Flyway), springdoc-openapi 3.2.1, Spring AI 2.1.x BOM

**Storage**: PostgreSQL 18, schema managed by Flyway

**Testing**: JUnit, AssertJ, Spring Boot Test, Spring Security Test, Testcontainers 2.x

**Target Platform**: JVM server; local development on macOS with Docker

**Project Type**: web service

**Performance Goals**: full verification within 5 minutes after dependencies are downloaded

**Constraints**: no secrets in the repository; no live AI calls in tests

**Scale/Scope**: foundation only; no business endpoints or tables

## Constitution Check

| Gate | Before research | After design |
|------|-----------------|--------------|
| I. Money Accuracy | N/A: no amounts | N/A |
| II. User Confirms AI Output | N/A: no recognition | N/A |
| III. Price-History-Ready Data | N/A: no business data (FR-013) | N/A |
| IV. Grounded AI Assistant | N/A: no assistant | N/A |
| V. Consistent, Accessible Design | N/A: no UI | N/A |
| Technology Standards: backend | Pass | Pass, with the deferral below |
| Security and Privacy | Pass | Pass: external secrets, token auth, safe logging |
| Workflow: specify, plan, tasks | Pass | Pass |

**Deferral**: no AI model provider is chosen, so only the Spring AI version management is added. No
provider library or AI code exists yet. FR-012 is therefore only prepared here; the first AI feature
must add a provider and show it can be switched by configuration.

HTTPS is a deployment concern; local development uses HTTP, which the constitution allows.

## Project Structure

### Documentation (this feature)

```text
specs/001-backend-foundation/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/http-api.md
└── tasks.md             # created by /speckit-tasks
```

### Source Code (repository root)

```text
ms/
├── pom.xml
├── mvnw, mvnw.cmd, .mvn/
├── compose.yaml
├── .env.example
├── .gitignore
├── README.md
└── src/
    ├── main/
    │   ├── java/com/example/receiptlens/
    │   │   ├── ReceiptLensApplication.java
    │   │   └── common/
    │   │       ├── security/
    │   │       ├── error/
    │   │       └── openapi/
    │   └── resources/
    │       ├── application.yaml
    │       ├── application-local.yaml
    │       └── db/migration/V1__baseline.sql
    └── test/java/com/example/receiptlens/
```

**Structure Decision**: one Maven module in `ms/`, packaged by feature. Shared concerns live under
`common/`; each later feature adds a sibling package. `com.example.receiptlens` is a placeholder
base package.

## Complexity Tracking

No constitution violations.
