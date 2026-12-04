# HTTP Contract: Backend Project Foundation

Default port 8080, changeable with `SERVER_PORT`.

| Path | Access | Result |
|------|--------|--------|
| `GET /actuator/health` | public | 200 `{"status":"UP"}`; 503 when the database is unavailable |
| `GET /v3/api-docs`, `/swagger-ui.html` | public, `local` profile only | API documentation |
| everything else, including `/api/v1/**` | bearer token | 401 without a valid token |

There are no business endpoints yet. Health responses show no component details to anonymous
callers.

## Authentication

`Authorization: Bearer <JWT>`, signed with the private key matching the configured public key, with
an unexpired `exp`.

## Errors

Content type `application/problem+json`:

```json
{"type": "about:blank", "title": "Bad Request", "status": 400, "detail": "Request is invalid",
 "instance": "/api/v1/example"}
```

Validation failures add `errors`: a list of `{"field", "message"}`. Responses never contain stack
traces, exception class names or SQL.
