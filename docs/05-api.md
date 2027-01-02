# API

## Overview

The FoodStock API is the communication layer between FoodStock-Mobile and FoodStock-Home.

The backend is authoritative for all persistent application state and business-critical operations.

The current API is an internal household API.

## Base URL

The current implementation does **not** use an `/api/v1` prefix.

Endpoints are therefore exposed directly from the backend root.

Example:

```text
http://<foodstock-host>:8000
```

FastAPI's interactive API documentation is available at:

```text
http://<foodstock-host>:8000/docs
```

The generated OpenAPI specification is available through the FastAPI application.

## Language

Since 1.0.8. The header `Accept-Language` chooses the language of all texts for the user, for example
`Accept-Language: en` or `Accept-Language: en-US,en;q=0.9,de;q=0.5`. Without the header, or if it names no language
that FoodStock has, the texts are German as before. `Content-Language` in the answer names the language that was used.

Only `detail` of errors and the [recipe prompt](#recipe-prompt) are translated. Data is never translated: product names,
locations, units like `Stück`, and the `reason` of a transaction stay as they were stored.
[Localization](07-localization.md) lists the languages.

## Authentication

Authenticated endpoints require a bearer access token.

### Obtain token

```http
POST /auth/token
Content-Type: application/x-www-form-urlencoded
```

Form fields:

```text
username
password
```

Example response:

```json
{
  "access_token": "<jwt>",
  "token_type": "bearer"
}
```

The client should send the token with subsequent authenticated requests:

```http
Authorization: Bearer <jwt>
```

After five wrong passwords for the same user name from the same address within a minute, the endpoint answers
`429` until the oldest of them is a minute old. `Retry-After` contains the seconds to wait. A successful
login resets the counter. Other users and other addresses are not affected.

Capital letters and surrounding spaces in the user name do not matter. Only if two users have almost the same name,
it has to be spelled exactly.

A new password ends all sessions of that user: every request with an older token returns `401`. This
also applies to administrators who change their own password. Tokens issued before version 1.0.4 stay
valid until they expire or the password is changed.

The current implementation does not provide refresh tokens or logout.

## Current User

```http
GET /auth/me
Authorization: Bearer <token>
```

Returns information about the authenticated user.

```json
{
  "id": 1,
  "username": "...",
  "role": "user" | "admin",
  "active": true,
  "created_at": "..."
}
```

## Dashboard

```http
GET /dashboard
Authorization: Bearer <token>
```

Returns inventory metrics.

```json
{
  "inventory_units": 42,
  "expiring": {
    "expired": 0,
    "urgent": 2,
    "soon": 3,
    "upcoming": 8
  },
  "shopping_items": 5,
  "maintenance": {
    "due": 1,
    "soon": 2
  }
}
```

`maintenance` exists since 1.0.6: tasks due today or earlier, and tasks due within the next 7 days.

## System Endpoints

### Root

```http
GET /
```

Returns application status and version information.

### Health

```http
GET /health
```

Checks application/database availability.

### Database configuration

```http
GET /database-configured
```

Returns non-secret database connection metadata used for diagnostics/setup.

Passwords, secrets, and credentials must never be returned.

## Users

User administration is restricted to administrators.

### List users

```http
GET /users
Authorization: Bearer <admin-token>
```

### Create user

```http
POST /users
Authorization: Bearer <admin-token>
```

### Update user

```http
PATCH /users/{user_id}
Authorization: Bearer <admin-token>
```

Users can be activated/deactivated and their roles can be changed.

An administrator cannot deactivate their own account or remove their own administrator role (`422`).

## Storage Locations

### List locations

```http
GET /storage-locations
Authorization: Bearer <token>
```

Returns active storage locations.

### Create location

```http
POST /storage-locations
Authorization: Bearer <admin-token>
```

### Update location

```http
PATCH /storage-locations/{location_id}
Authorization: Bearer <admin-token>
```

Storage locations support hierarchical relationships through `parent_id`.

Names are unique. An existing name returns `409`. Creating a location whose name belongs to a
deactivated location activates that location again.

## Products

### List products

```http
GET /products
Authorization: Bearer <token>
```

By default, only active products are returned.

To include inactive products:

```http
GET /products?include_inactive=true
```

### Get product

```http
GET /products/{product_id}
Authorization: Bearer <token>
```

### Create product

```http
POST /products
Authorization: Bearer <token>
```

Product creation is available to authenticated users.

A barcode must be unique when provided, also among the [further barcodes](#further-barcodes) of all products.
An empty barcode counts as none.

`minimum_stock` and `ideal_stock` can be at most 100000. Larger values stored by older versions stay
readable. `default_storage_location_id` must be the ID of an existing storage location.

`package_size` is the number of pieces in one package, 1 to 1000 and 1 by default (since 1.0.5). Clients
use it to suggest a quantity. `quantity` in all other requests still counts pieces. It can also be set
while storing a package, see [Add inventory](#add-inventory).

### Update product

```http
PATCH /products/{product_id}
Authorization: Bearer <admin-token>
```

Product modification requires administrator privileges.

Returns `409` if the barcode is already in use, also as a further barcode of this product. Changed values for `minimum_stock` and
`ideal_stock` update the shopping list immediately.

### Deactivate product

```http
DELETE /products/{product_id}
Authorization: Bearer <admin-token>
```

The current implementation does not physically delete the product.

It sets:

```text
active = false
```

and returns a deactivation result.

### Further barcodes

Since 1.0.7. A single bottle and a six-pack have different barcodes, but are the same product. Stock is always
counted in pieces, and each barcode has its own `package_size`. `barcode` and `package_size` of the product
belong together and stay the main ones. Every product contains the others in the order in which they were added:

```json
"extra_barcodes": [{"barcode": "4001234567897", "package_size": 6}]
```

```http
POST /products/{product_id}/barcodes
Authorization: Bearer <token>
Content-Type: application/json

{"barcode": "4001234567897", "package_size": 6}
```

Every user can add a barcode. `package_size` is 1 if left out.

-   `201` with the product
-   `200` with the product if the barcode already belongs to it, as main or further one. Nothing changes, not
    even the size
-   `409` if it belongs to another product, which can also be a deactivated one. The text contains its name
-   `422` if it contains a slash, a line break or another control character, or is only `.` or `..`. It could
    neither be scanned nor removed later. Main barcodes are not checked for this, and keep such characters when
    their product is merged into another one

```http
PATCH /products/{product_id}/barcodes/{barcode}
DELETE /products/{product_id}/barcodes/{barcode}
Authorization: Bearer <admin-token>
```

`PATCH` expects `{"package_size": 6}`. Both return the product, and `404` if it does not have this further
barcode. To make a further barcode the main one, delete it here first and then set it with
`PATCH /products/{product_id}`.

### Merge products

```http
POST /products/{product_id}/merge
Authorization: Bearer <admin-token>
Content-Type: application/json

{"source_id": 12}
```

Since 1.0.7. Merges product 12 into the one in the address, and returns that one. This cannot be undone.

-   Packages and transactions move with their quantities, dates and IDs. `stock` is the sum of both. Withdrawals
    of both products can still be undone, unless their missing stock is settled by merging, see below (`409`).
-   All barcodes of the other product become further barcodes, each with its package size. If this product has no
    main barcode, it stays that way.
-   Name, brand, stock targets, location and image of this product stay. Only if it has no image, it gets the one
    of the other product.
-   The other product is deleted with its image and its entry on the shopping list. The history gets a transaction
    `merged` with the quantity 0 and the reason `Zusammengeführt mit „Name“`.

If one product has missing stock and the other one has packages, the missing pieces were taken from these
packages. They are subtracted from those that expire first, so that the packages on the list match `stock` as
after every booking. Two kinds of transactions `corrected` explain it, together they are 0:
`schon vor dem Zusammenführen entnommen` and `Fehlmenge beim Zusammenführen verrechnet`. If one of the products
has a [`surplus`](#surplus-from-older-versions), nothing is subtracted. The surplus stays, and grows by the
missing stock of the other product as far as there are packages. Example: 5 listed and 2 missing, merged with a
product of which 3 are missing, result in a `stock` of 0 and a `surplus` of 5. A correction resolves it.

-   `404` if one of the products does not exist, for example because it was merged before
-   `409` if this product is deactivated. The other one may be
-   `422` if both are the same

Everything is saved together or not at all. A booking for the other product at the same time is either moved
along, or refused with `404`. If a booking from before is sent again with its `client_operation_id`, the answer
is `already_applied` with the stock of this product, even though the address still contains the old ID.

### Upload product image

```http
POST /products/{product_id}/image
Authorization: Bearer <admin-token>
Content-Type: multipart/form-data
```

Supported image types:

```text
image/jpeg
image/png
image/webp
```

The form field is called `file`. Its declared type must be one of these, and the file signature must
belong to one of these formats as well. The signature decides how the image is stored and delivered.

Maximum upload size:

```text
10 MB
```

A larger upload is stopped while it is being received. The image is stored in the persistent FoodStock
filesystem and replaces the previous one. The response is the product. Its `updated_at` changes with
every new image, while `image_path` can stay the same.

Returns `413` if the image is too large, `415` if it is not an allowed image and `422` if the file is
missing.

### Load product image

```http
GET /products/{product_id}/image
Authorization: Bearer <token>
If-None-Match: "<etag of the stored copy>"
```

Returns the image itself, or `404` if the product has none. The response contains an `ETag`. A client
that sends it back in `If-None-Match` receives an empty `304` as long as the image is unchanged.

### Take the image from Open Food Facts

```http
POST /products/{product_id}/image/external
Authorization: Bearer <admin-token>
```

Looks up the product's barcode at Open Food Facts, or else its first further one, stores the image found
there and returns the product. All other product data stays unchanged. The request has no body and can take up to 20 seconds.

The image is only loaded via HTTPS from `openfoodfacts.org` and its subdomains, also after redirects.
The rules for uploads regarding size and format apply here too.

-   `404` if Open Food Facts has no image
-   `422` if the product has no barcode
-   `502` if Open Food Facts cannot be reached or does not deliver a usable image

In all these cases an existing image is kept.

### Delete product image

```http
DELETE /products/{product_id}/image
Authorization: Bearer <admin-token>
```

Removes the image and returns the product with `image_path: null`. Deleting a missing image is not an
error.

## Barcode Lookup

```http
GET /scan/{barcode}
Authorization: Bearer <token>
```

The backend first checks the local product database, including further barcodes.

If no local product exists, it queries Open Food Facts.

Possible result flow:

```text
Local product found
    ↓
return local product

Local product not found
    ↓
Open Food Facts lookup
    ↓
return optional suggestion
```

Open Food Facts data is not automatically inserted into the FoodStock database.

The response may contain:

```json
{
  "found": false,
  "source": "openfoodfacts",
  "suggestion": {
    "barcode": "...",
    "name": "...",
    "manufacturer": "...",
    "category": "...",
    "remote_image_url": "...",
    "package_size": 10
  }
}
```

`package_size` (since 1.0.6) is read from the quantity or the name at Open Food Facts, for example
`10 Stück` or `6 x 1,5 l`, and `null` if there is no clear number above 1. It is a guess: a pack of chewing
gum also has "15 Stück". A client must ask before using it.

For a known product, `package_size` next to `product` (since 1.0.7) is the number of pieces in the package with
exactly the scanned barcode. `product.package_size` always belongs to the main barcode. For an unknown product it
is `null`.

`package_size_hint` contains the same kind of guess as above from the name of a known product, as long as its
`package_size` is 1. It is `null` if a further barcode was scanned.

### Refresh data of a known product

```http
GET /products/{product_id}/external
Authorization: Bearer <token>
```

Looks up the product's barcode at Open Food Facts and returns `found`, `source` and `suggestion`
in the format shown above. Without a main barcode, the first further one is used. `suggestion.barcode` tells
which one it was, and `suggestion.package_size` belongs to the package with this barcode. The local product is never changed. A client must show the difference
and send accepted values with `PATCH /products/{product_id}`.

Returns `422` if the product has no barcode and `502` if Open Food Facts cannot be reached.

## Inventory

### Add inventory

```http
POST /inventory
Authorization: Bearer <token>
Content-Type: application/json
```

The request can contain:

-   Product ID
-   Quantity
-   Optional expiration date
-   Optional storage location
-   Optional `settle_missing`, `false` if left out
-   Optional `package_size`, 1 to 1000 (since 1.0.6)
-   Optional `barcode`, the one that was scanned (since 1.0.7)
-   Optional `client_operation_id`

The backend creates an inventory entry.

If no storage location is supplied, the product's default storage location is used when available.

`package_size` is remembered for the product and suggested next time. It changes no quantity: ten eggs are
always sent as `"quantity": 10`. Every user can set it here, although only administrators can change a product.
With `barcode`, it is remembered for this barcode instead. If the barcode does not belong to the product any
more, the packages are stored as usual and no size changes.

A successful response contains the created inventory ID and current product stock.

#### New packages while stock is missing

A negative `stock` means that more was taken than was booked. Only the user knows whether this was
already part of the new packages. A client should ask and answer with `settle_missing`. Example with a
`stock` of -2 and 6 new:

| `settle_missing` | Meaning | New entry | `stock` |
|---|---|---|---|
| `true` | The 2 were taken from these packages | 4 | 4 |
| `false` | The 2 came from packages that were never booked | 6 | 6 |

If more is missing than is added, `true` uses the new entry up at once: with a `stock` of -8 and 6 new,
the entry is `consumed` and `stock` is -2.

`settle_missing` has no effect if nothing is missing, or if other packages are listed (`surplus` above
0). In the second case only a correction resolves the missing stock.

The transaction `added` always shows the full quantity. Further transactions `corrected` explain the rest:

-   `true`: `schon vor dem Einlagern entnommen` for the new entry, with its `expiration_date`, and
    `Fehlmenge mit der neuen Packung verrechnet` for the missing stock. Together they are 0.
-   `false`: `Fehlmenge beim Einlagern ausgebucht` for the missing stock.

### Consume inventory

```http
POST /products/{product_id}/consume
Authorization: Bearer <token>
Content-Type: application/json
```

The request specifies:

-   Quantity
-   Optional reason
-   Optional `inventory_id`
-   Optional `client_operation_id`

Without `inventory_id` the backend selects the inventory entries itself and performs FEFO consumption.

### Consume a specific package

With `inventory_id` (the `id` from `GET /inventory`) exactly this entry is reduced:

```json
{
  "quantity": 1,
  "inventory_id": 17,
  "client_operation_id": "550e8400-e29b-41d4-a716-446655440000"
}
```

Idempotency, transaction history and shopping list work as in a normal consumption, and so does the
response. No other entry is touched and no missing stock is created. If the entry cannot supply the
quantity, nothing is booked:

-   `404` if the entry does not exist or belongs to another product
-   `409` if the entry is no longer active or holds less than the requested quantity

### FEFO

Consumption uses:

**FEFO — First Expire, First Out**

The backend consumes active inventory with the earliest known expiration date first.

If the available stock is insufficient, the remaining quantity is represented as missing stock.

### Correct inventory

```http
POST /products/{product_id}/correct
Authorization: Bearer <admin-token>
Content-Type: application/json
```

Inventory correction is an administrator operation.

The request specifies:

-   `quantity_delta`: new total stock minus current `stock`, from -1000 to 1000
-   `reason`: at least 3 characters
-   `packages`: the packages that are gone, with their `id` from `GET /inventory`
-   Optional `client_operation_id`

```json
{
  "quantity_delta": -3,
  "reason": "Nachgezählt",
  "packages": [
    {"inventory_id": 7, "quantity": 2},
    {"inventory_id": 9, "quantity": 1}
  ],
  "client_operation_id": "550e8400-e29b-41d4-a716-446655440000"
}
```

The quantities in `packages` must add up to what is on the list too much:

```text
sum of all active entries of the product - max(0, new total stock)
```

Normally this is the amount of the correction, or all packages if more is gone than was there. The
rest then becomes missing stock.

The backend never chooses between packages. `packages` can be left out, empty or `null` if there is
nothing to choose: no package or every package is gone, or the product has only one active entry. A
client can propose the first entries of `GET /inventory`, which are in the order of consumption.

Positive corrections settle missing stock first. The rest becomes a new entry without an expiration date.

If the correction is refused, nothing is booked:

-   `404` if an entry does not exist or belongs to another product
-   `409` if an entry is no longer active or holds less than the requested quantity
-   `422` if `packages` is needed but missing, does not add up, or names an entry twice
-   `422` if `quantity_delta` is 0, except to resolve a `surplus`

Each entry touched is recorded as a transaction with the event `corrected`.

### Surplus from older versions

Until version 1.0.3, corrections downwards left the packages on the list. Such products list more than
their `stock`, and `GET /products/{product_id}` reports the difference as `surplus`. It stays until a
correction, because only the user knows which packages are gone. Example: `stock` 3, listed 5,
`surplus` 2.

-   3 are really there: `quantity_delta` 0 with `packages` of 2 together
-   4 are really there: `quantity_delta` 1 with `packages` of 1 together
-   5 are really there: `quantity_delta` 2 without `packages`

After any correction `surplus` is 0.

### List inventory

```http
GET /inventory
Authorization: Bearer <token>
```

The current implementation supports status filtering.

The default status filter is active inventory.

Each entry contains `product_name` and `manufacturer`. `manufacturer` holds the brand. It is stored
separately from the name, and clients put it in front of the name when they display a product.

`added_at` is the time when the package was stored (since 1.0.5). Undoing a withdrawal does not change it.

### Expiring inventory

```http
GET /expiring?days=14
Authorization: Bearer <token>
```

Returns active inventory entries with an expiration date within the requested number of days, in the
same format as `GET /inventory`.

The accepted range is currently:

```text
0–365 days
```

## Idempotent Inventory Operations

Inventory-changing operations support:

```text
client_operation_id
```

The identifier should be generated by the client for each logical operation. Random UUIDs (version 4) are
intended. Version 5 is refused with `422`, because the backend uses it for its own entries.

Example:

```json
{
  "product_id": 42,
  "quantity": 2,
  "client_operation_id": "550e8400-e29b-41d4-a716-446655440000"
}
```

If the same operation is submitted again with the same identifier, the backend detects the existing transaction and does not execute the operation twice.

Typical response:

```json
{
  "status": "already_applied",
  "stock": 5
}
```

This also applies if the same operation arrives several times at once, or if its product was merged into another
one in the meantime.

This mechanism is intended to support safe retries and the planned offline-first mobile application.

## Shopping List

### List shopping list

```http
GET /shopping-list
Authorization: Bearer <token>
```

Returns the current shopping-list entries. Deactivated products are never listed.

The response includes product information such as:

-   Product ID
-   Product name
-   Manufacturer (brand)
-   Unit
-   Required quantity
-   Status

### Update shopping-list status

```http
PATCH /shopping-list/{product_id}
Authorization: Bearer <token>
Content-Type: application/json
```

The current implementation identifies a shopping-list entry by product ID.

The status update is associated with the authenticated user.

If new stock is added and the product is still below its minimum stock, a `purchased` item returns to
`on_list` with the remaining quantity. If nothing is missing any more, the item is removed.

## Transactions

Transaction history is restricted to administrators.

### List transactions

```http
GET /transactions?limit=100
Authorization: Bearer <admin-token>
```

The current result limit range is:

```text
1–500
```

The transaction response contains the transaction data together with associated product and user information.
`expiration_date` is the date of the package that was changed. It is `null` for packages without a date
and for missing stock.

The event `merged` (since 1.0.7) has the quantity 0, see [Merge products](#merge-products). Clients should show
events they do not know.

`undone` tells whether a withdrawal (`consumed`) was undone. It is `null` for all other transactions, which
cannot be undone.

The transaction table is currently the authoritative history of inventory mutations.

### Undo a withdrawal

```http
POST /transactions/{transaction_id}/undo
Authorization: Bearer <admin-token>
```

Puts back what was taken by mistake, into the same packages with their expiration date and location.
A withdrawal from several packages has one transaction for each of them. They are undone together,
whichever ID is sent. The history is not changed: each of them gets a further transaction `corrected`
with the reason `Auslagerung rückgängig gemacht`.

```json
{"status": "undone", "stock": 3}
```

- Sending the request again changes nothing and returns `already_applied`.
- If more was taken than was there, the missing stock is reduced again. If it was settled in the
  meantime, the answer is `409` and nothing is booked.
- Several withdrawals are best undone from the newest to the oldest. In the other order, the later one
  may already be settled with the packages that are back.
- If the stock was corrected after the withdrawal, undoing it adds the quantity once more.
- If more was taken afterwards although nothing was listed any more, it is subtracted from the
  packages that are back.

## Maintenance

Recurring or single jobs in the household, for example changing a water filter (since 1.0.6). Every user can
see them and enter that they are done. Creating, changing and removing them needs an administrator.

```json
{
  "id": 3,
  "name": "Wasserfilter wechseln",
  "note": null,
  "interval_count": 4,
  "interval_unit": "week",
  "due_date": "2027-01-29",
  "last_done_on": "2027-01-01",
  "last_done_by": "arma",
  "active": true
}
```

`interval_unit` is `day`, `week`, `month` or `year`. Without an interval, both fields are `null`: the task is a
single job. Its `due_date` is `null` once it is done.

| Request | Effect |
|---|---|
| `GET /maintenance` | All tasks that are not removed, earliest date first |
| `POST /maintenance` | New task: `name`, `due_date`, optional `note`, `interval_count` and `interval_unit` |
| `PATCH /maintenance/{task_id}` | Changes only the values sent. A new interval does not move the due date. `"active": true` brings back a removed task |
| `DELETE /maintenance/{task_id}` | Hides the task, its history is kept |

### Enter that a task is done

```http
POST /maintenance/{task_id}/done
```

The body is a JSON object, at least `{}`. Both fields are optional: `done_on`, today if left out, and
`client_operation_id`. With the same identifier, the task is entered only once, as with inventory operations.

```json
{"status": "done", "completion_id": 7, "task": {"id": 3, "due_date": "2027-01-29", "…": "…"}}
```

The next date is counted from the day on which the task was done, not from the day on which it was due. At
the end of a month it stays in the month: one month after January 31 is February 28.

- `422`: `done_on` is in the future.
- `409`: the single job is done already, or `done_on` is not after the latest entry. Nothing is entered.

### History and undo

```http
GET /maintenance/{task_id}/history
POST /maintenance/{task_id}/history/{completion_id}/undo
```

The history names day and user of each entry, latest first. Only the latest entry can be undone, by the user who
made it or by an administrator. `can_undo` tells whether this applies to the current user. The earlier due date
returns, unless it was changed by hand in the meantime. The entry stays in the history with `"undone": true`.
Undoing it again changes nothing and returns `already_applied`.

## Recipe Prompt

```http
GET /ai/prompt
Authorization: Bearer <token>
```

Returns generated recipe-prompt text based on the current inventory.

The endpoint does **not** call an AI provider.

It only generates structured prompt text, in the [language](#language) of the request.

An AI provider can be integrated separately in the future.

## HTTP Status Codes

The API uses standard HTTP status codes.

Common examples include:

```text
200 OK
201 Created
304 Not Modified
400 Bad Request
401 Unauthorized
403 Forbidden
404 Not Found
409 Conflict
413 Payload Too Large
415 Unsupported Media Type
422 Validation Error
429 Too Many Requests
502 Bad Gateway
503 Service Unavailable
```

The exact response body depends on the endpoint and FastAPI validation behavior.

## Error Format

Every error has the same format:

```json
{
  "detail": "Name fehlt, Sollbestand darf höchstens 100000 sein",
  "code": "invalid_input"
}
```

`detail` is always one text that can be shown to the user, also for invalid input (`422`), in the
[language](#language) of the request. Only an unknown address (`Not Found`) and a wrong method (`Method Not Allowed`)
have the same English text in every language.

`code` exists since 1.0.8. It is the same in every language and stays the same in later versions, so clients should
check it instead of `detail`. New codes can be added, clients should then show `detail`.

| Status | `code` | Meaning |
|---|---|---|
| 400 | `unreadable_request` | The form of an upload or a login cannot be read |
| 401 | `login_failed` | Wrong user name or password, or the user is not active. The answer does not tell which |
| 401 | `not_logged_in` | The request has no token |
| 401 | `token_invalid` | The token is unusable or has expired |
| 401 | `password_changed` | The password was changed after the token was issued |
| 401 | `user_inactive` | The user has been deactivated or no longer exists |
| 403 | `admin_required` | Only for administrators |
| 403 | `completion_of_other_user` | Only administrators can undo what someone else has entered as done |
| 404 | `unknown_address` | There is no such endpoint. An older server answers the same without `code` |
| 404 | `product_not_found` | Product not found |
| 404 | `user_not_found` | User not found |
| 404 | `location_not_found` | Location not found |
| 404 | `image_not_found` | The product has no image |
| 404 | `external_image_not_found` | Open Food Facts has no image for the barcode |
| 404 | `package_of_other_product` | `inventory_id` does not belong to this product |
| 404 | `further_barcode_not_found` | The product does not have this further barcode |
| 404 | `shopping_item_not_found` | The product is not on the shopping list |
| 404 | `transaction_not_found` | Transaction not found |
| 404 | `task_not_found` | Task not found |
| 404 | `completion_not_found` | Completion not found |
| 405 | `method_not_allowed` | The endpoint exists, but not with this method |
| 409 | `username_taken` | Username taken |
| 409 | `location_taken` | Location taken |
| 409 | `removed_location_taken` | A removed storage location has this name. Creating it again brings it back |
| 409 | `barcode_taken` | Another product has this barcode, as its main or as a further one |
| 409 | `barcode_already_further` | The new main barcode is already a further barcode of this product |
| 409 | `barcode_of_other_product` | The new further barcode belongs to another product |
| 409 | `package_gone` | The chosen package is not in stock any more |
| 409 | `package_too_small` | The chosen package does not contain enough |
| 409 | `product_removed` | Products can only be merged into an active one |
| 409 | `not_a_withdrawal` | Only withdrawals can be undone |
| 409 | `missing_stock_settled` | The withdrawal cannot be undone, its missing stock has been settled |
| 409 | `task_already_done` | The task has no due date left |
| 409 | `task_done_since` | The task was already entered as done on this or a later day |
| 409 | `operation_of_other_task` | `client_operation_id` belongs to another task |
| 409 | `not_latest_completion` | Only the latest entry can be undone |
| 413 | `image_too_large` | More than 10 MB |
| 415 | `image_type_not_allowed` | Neither JPEG, PNG nor WebP |
| 422 | `invalid_input` | One or more fields are invalid, `detail` names all of them |
| 422 | `unreadable_request` | The body is not valid JSON |
| 422 | `unstorable_input` | The database cannot store a value, for example a far too large number in the address |
| 422 | `unknown_location` | The storage location in the request does not exist |
| 422 | `cannot_deactivate_self` | Cannot deactivate self |
| 422 | `cannot_demote_self` | Administrators cannot remove their own rights |
| 422 | `image_missing` | The upload has no field `file` |
| 422 | `product_without_barcode` | Open Food Facts can only be asked with a barcode |
| 422 | `correction_is_zero` | `quantity_delta` is 0 and there is no surplus to settle |
| 422 | `packages_required` | There is more than one package, `packages` has to name the ones that are gone |
| 422 | `packages_do_not_add_up` | The quantities in `packages` do not match the correction |
| 422 | `merge_with_itself` | Merge with itself |
| 422 | `interval_incomplete` | `interval_count` and `interval_unit` belong together |
| 422 | `due_date_missing` | A repeating task needs `due_date` |
| 422 | `date_in_future` | `done_on` is later than today |
| 429 | `too_many_attempts` | `Retry-After` contains the seconds to wait |
| 502 | `open_food_facts_unreachable` | Open food facts unreachable |
| 502 | `external_image_unusable` | Open Food Facts delivered something else than an image |
| 503 | `database_unreachable` | Only for `/health` |
| 503 | `product_busy` | Another change of this product took too long |
| 503 | `other_product_busy` | The same for another product that is involved, or for the assignment of barcodes |
| 503 | `task_busy` | The same for a maintenance task |

`503` means that nothing was changed and the same request can be sent again.

An unexpected error (`500`) is the only answer that is plain text and has no `code`.

## API and Offline Synchronization

The backend is authoritative.

The planned mobile application may maintain a local representation of application data for offline use, but synchronization must ultimately use the FoodStock API.

For state-changing operations:

```text
Mobile
   │
   │ operation + client_operation_id
   ▼
FoodStock API
   │
   ├── validate
   ├── execute
   ├── record transaction
   └── return authoritative state
```

The mobile client should not assume that an operation succeeded solely because it was stored locally.

The backend response determines the authoritative server state.

## Future: Product Groups

The current API does not expose product-group management or product-equivalence matching.

The initial mobile application should work with concrete products and their barcodes.

A future API may provide product-group functionality for use cases such as:

-   Finding equivalent products
-   Aggregating stock across equivalent products
-   Shopping-list recommendations
-   Product substitutions
-   Product similarity

Future API design must preserve the distinction between a concrete product and a product group.

For example:

```text
Concrete products:

ALDI Milk 1.5%
REWE Milk 1.5%
Lidl Milk 1.5%

Product group:

Milk 1.5%
```

The API must not automatically replace one concrete product with another merely because both belong to the same product group.

Automatic product matching is a future feature and is not part of the current API contract.

## API Stability

The current API is an internal household API and does not currently use URL-based API versioning.

Before FoodStock-Mobile becomes dependent on the API, request and response models should be treated as a formal client contract.

Breaking changes should be handled deliberately.

Possible future strategies include:

-   Backward-compatible changes
-   Explicit API versioning
-   Migration periods
-   Versioned OpenAPI contracts

The current implementation should not be described as `/api/v1` until such a prefix actually exists in the backend.

## OpenAPI

FastAPI automatically exposes the implemented API through OpenAPI.

The interactive documentation is available at:

```text
/docs
```

This generated specification should be treated as the most direct representation of the currently implemented endpoint surface.

`openapi/openapi.yaml` is a copy of it. A backend test fails if the file no longer matches. It is
written anew with:

```bash
cd backend/foodstock
python tests/test_openapi.py --write
```

When the mobile application is developed, the API documentation and generated OpenAPI schema should be kept synchronized with the backend implementation.  
:::{"fallbackMarkdown":"","reference":{"matched\_text":" ","prefix":null,"start\_idx":30033,"end\_idx":30033,"safe\_urls":\[\],"refs":\[\],"alt":"","prompt\_text":null,"type":"sources\_footnote","sources":\[{"title":"HA-FoodStock/docs/03-backend.md at docs · Armageddit/HA-FoodStock · GitHub","url":"https://github.com/Armageddit/HA-FoodStock/blob/docs/docs/03-backend.md","attribution":"GitHub"}\],"has\_images":false},"showLoginRequiredCard":false}
