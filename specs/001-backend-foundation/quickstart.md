# Quickstart: validating the backend foundation

## Prerequisites

- JDK 21: `export JAVA_HOME=$(/usr/libexec/java_home -v 21)`
- Docker, running
- OpenSSL

## Setup (from `ms/`)

Copy `.env.example` to `.env` and generate the local key pair as described in `ms/README.md`.

```sh
docker compose up -d
set -a; source .env; set +a
./mvnw spring-boot:run -Dspring-boot.run.profiles=local
```

## Checks

| # | Action | Expected |
|---|--------|----------|
| 1 | `curl -i localhost:8080/actuator/health` | 200, `UP` |
| 2 | `docker compose stop`, repeat 1, then `docker compose start` | 503, then 200 again |
| 3 | `curl -i localhost:8080/api/v1/anything` | 401 Problem Details |
| 4 | Open `http://localhost:8080/swagger-ui.html` | documentation loads |
| 5 | `./mvnw verify` with no AI credentials | build succeeds, within 5 minutes |
| 6 | Unset a required variable and start | startup fails and names it |
| 7 | `git status --ignored` | `.env` and keys are ignored |

Valid tokens and validation errors are covered by automated tests. Expected responses are in the
[HTTP contract](contracts/http-api.md).
