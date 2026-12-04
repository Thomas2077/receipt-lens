# Receipt Lens backend

## Prerequisites

- JDK 21: `export JAVA_HOME=$(/usr/libexec/java_home -v 21)`
- Docker, running
- OpenSSL

All commands run from `ms/`.

## First-time setup

```sh
mkdir -p keys
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out keys/private.pem
openssl pkey -in keys/private.pem -pubout -out keys/public.pem
```

`keys/` is ignored by git. Never commit it.

## Run

```sh
docker compose up -d --wait
./mvnw spring-boot:run -Dspring-boot.run.profiles=local
curl -i http://localhost:8080/actuator/health
```

The database structure is migrated automatically at startup.

## Settings

Local values are in `src/main/resources/application.yaml` and `compose.yaml`. They are for local
development only. Other environments must override them, for example with
`SPRING_DATASOURCE_URL`, `SPRING_DATASOURCE_USERNAME`, `SPRING_DATASOURCE_PASSWORD` and
`SERVER_PORT`.
