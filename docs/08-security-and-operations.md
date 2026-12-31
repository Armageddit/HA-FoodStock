# Security and Operations

## Threat Model

FoodStock is intended for private household use.

The primary security goals are:

-   protect household inventory data
-   prevent unauthorized inventory changes
-   protect user credentials
-   prevent direct database access
-   avoid exposing secrets
-   prevent accidental Internet exposure

## Network Security

PostgreSQL must not be exposed to the Internet.

Remote application access should use:

-   VPN
-   or another explicitly secured HTTPS access layer

The application should not assume that a private LAN is automatically secure.

## Authentication

Authentication uses JWT access tokens.

Tokens must:

-   have an expiration time
-   be transmitted only over a trusted connection
-   never be logged
-   never be stored in source control

The JWT secret must be unique to the installation.

Changing a password ends all sessions of that user. Use this if a device is lost.

Repeated wrong passwords are slowed down to five attempts per minute for each user name and address. This does not replace a strong password.

## Password Security

Passwords are stored as hashes.

Passwords must never appear in:

-   logs
-   API responses
-   database dumps in plain text
-   configuration examples
-   source code

## Configuration Secrets

Database credentials and JWT secrets must be supplied through protected configuration.

The default placeholder JWT secret must never be used for a real installation.

The add-on refuses to start with this placeholder or with a secret shorter than 32 characters.

## Home Assistant Access

The add-on sets `homeassistant_api: true`. According to the Home Assistant documentation, it thereby acts as an administrator of Home Assistant.

FoodStock only uses this access to set its four sensors and to send the daily message. `SUPERVISOR_TOKEN` must be treated like an administrator password: it is never stored, logged or returned by the API.

## Product Image Uploads

The current API accepts:

-   JPEG
-   PNG
-   WebP

The upload size is limited to 10 MB.

Files are stored under the FoodStock data directory using generated product-based filenames.

The declared type and the file signature must both belong to one of these formats. The signature decides how the file is stored and delivered. Larger uploads are stopped while they are being received.

## Database Security

The FoodStock database user should have only the permissions required by the application.

PostgreSQL administration credentials must not be used by the application.

## Backups

A production household installation should back up:

1.  PostgreSQL data
2.  FoodStock image files

Backups must be stored separately from the primary storage.

A restore test is required.

A backup that has never been restored successfully must not be considered verified.

## Logging

Logs must not expose:

-   passwords
-   JWT secrets
-   bearer tokens
-   database passwords
-   complete sensitive request bodies

Structured logging and request IDs are recommended future improvements.

## Operational Health

Current health endpoint:

```text
GET /health
```

A future readiness endpoint may distinguish:

```text
process is running
```

from:

```text
database is ready
```
