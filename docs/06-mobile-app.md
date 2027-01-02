# Mobile Application

## Purpose

FoodStock-Mobile is the Android client for household inventory management.

The mobile application must use the FoodStock Backend as its source of truth. Only while the backend is out of reach, it also asks Open Food Facts itself about products that are new.

## Responsibilities

The mobile client should handle:

-   camera barcode scanning
-   local OCR
-   UI state
-   local form validation
-   API communication
-   authentication token storage
-   user confirmation workflows

The backend handles:

-   inventory calculations
-   FEFO consumption
-   stock calculation
-   shopping-list calculation
-   authorization
-   persistence
-   transaction history

## Barcode Workflow

```text
Scan barcode
    |
    v
GET /scan/{barcode}
    |
    +-- local product found
    |       |
    |       v
    |    display product
    |
    +-- external suggestion
    |       |
    |       v
    |    ask user to confirm
    |
    +-- no result
            |
            v
        create product
```

If the server does not answer and the phone does not know the barcode, the app asks Open Food Facts itself while
storing. It sends only the barcode, with its own name and version as the user agent: nothing about the user, the
server, the login or the language. The request goes via https to `world.openfoodfacts.org` only, follows no redirect,
and has a time and a size limit. Only barcodes with a correct check digit are sent. An answer that does not look like
Open Food Facts, such as the login page of a hotel Wi-Fi, counts as no connection. The result is a suggestion like the
one from the server. If the server answers after all, its answer replaces the suggestion, and if the product exists
there when the booking arrives, its own name and details are kept.

A single barcode in the camera image counts at once. If there are several, the camera marks all of them. The user
taps one or keeps it in the middle for one second, while its mark fills up. If none is in the middle for two seconds,
or nothing is decided after three, the app lists them with their product names.

## Inventory Intake

Recommended workflow:

```text
Select or scan product
        |
        v
Enter quantity
        |
        v
Select or confirm location
        |
        v
Capture or enter expiration date
        |
        v
User confirms
        |
        v
POST /inventory
```

With FoodStock 1.0.5, a product can have a package size, for example 10 for a carton of eggs. The app then
suggests 10 as the quantity and offers buttons for one package more or less (`2 Packungen = 20 Stück`). Single
pieces stay possible, and consumption still starts at 1. The button to store names the quantity in pieces.

For a new product, the app asks how many pieces are in one package and stores nothing before this is answered
(FoodStock 1.0.5). One tap on 1 is enough for a single item, and a size from Open Food Facts is highlighted. The app
also asks without a connection if the phone does not know the barcode. For a known product, the size can be changed
while storing with FoodStock 1.0.6, where it is sent with the booking (`package_size`) and also waits offline.
Administrators can change it on the product page as well. Changing it keeps the number of packages, a quantity of
loose pieces entered by hand stays. A size read from the product name or from Open Food Facts is only offered:
chewing gum says 15 pieces, too.

An administrator can give a new product its image right away: a photo taken with the phone, or the one from
Open Food Facts. The photo can be cropped, also later on the product page.
The app shows the image from Open Food Facts before the choice. It loads only this preview itself, via https and only
from openfoodfacts.org. If the preview fails, the image can still be chosen, because the server fetches the one that
is stored. This happens in the background after the booking is confirmed, so the next item can be scanned at once. If
it fails, the package stays stored and the app offers to send it again. Without a connection, the image waits together
with the booking.

## Several Barcodes per Product

With FoodStock 1.0.7, a product can have further barcodes, for example a single bottle and the six-pack. Each
barcode has its own package size, and the stock is always counted in pieces. Scanning the six-pack suggests 6
pieces to store, consumption still starts at 1. A package size changed while storing is saved for the scanned
barcode (`barcode` and `package_size` of `POST /inventory`), also when the booking waits offline.

If a barcode is unknown, the scan page offers to assign it to an existing product instead of creating a new one.
Every user can do this, and an expiration date that was already captured stays. The product page lists all
barcodes. Administrators add, change and remove them there.

Administrators can also merge two products. The opened product stays, the other one is deleted, and its stock,
history and barcodes move over. The app shows both products and the resulting stock first, because this cannot be
undone. It also names the minimum and ideal stock of the deleted product, because they are dropped. If the barcode of
the deleted product is stored with 1 piece per package, the user can name the real package size there. Merging
starts only when no booking for the deleted product waits on this phone. Bookings that wait on other phones find
the remaining product by their barcode.

## Finding Stock

The stock page can be filtered by storage location, by expiration date and by the day of storing, each with
presets or a range of days. It can be sorted by name, expiration date or the latest intake. Several
locations are alternatives, the different conditions must all be met. A product shows only its matching
packages, with the total next to it (`2 von 5 Stück`). Active filters stay visible above the list and are
not saved when the app is closed. The day of storing needs FoodStock 1.0.5 (`added_at`).

## Maintenance Tasks

Maintenance tasks are hidden until the user switches them on in the options. The switch is stored on the phone
and needs FoodStock 1.0.6. The start page then shows how many tasks are due, and opens the list: due, within the
next 7 days, later, and finished one-time tasks.

One tap completes a task. The backend calculates the next date, the app offers to undo it. A task can also be
completed for an earlier day, and its history shows who completed it and when. Everybody can complete tasks and undo
their own last entry, administrators also create, edit and remove tasks and undo the last entry of others.

Completing needs a connection, it does not wait in the outbox. The last known list stays readable without one.

## Consumption

The mobile client sends the product and the quantity. Without a package, the backend takes the packages that expire first (FEFO).

If the packages differ in expiration date or location, the user can choose one. The app then also sends its `inventory_id`.

## Stock Correction

If fewer pieces are counted than recorded, the app asks which packages are missing and suggests those that expire first. The user decides, neither the app nor the backend chooses silently.

## Intake With Negative Stock

If more was consumed than recorded, the app asks before the next intake whether those pieces came from the new package, and sends the answer as `settle_missing`.

## Idempotency

For operations that may be retried, the client should generate a UUID and send it as `client_operation_id`.

The client must persist the operation ID until the server confirms the operation.

This is an idempotency mechanism, not a general synchronization protocol.

## OCR

OCR should run locally.

A recognized date is only a candidate until the user confirms it.

Dot matrix prints on cans and cartons are hard to read for ML Kit. The scanner therefore alternates between the plain camera image and three filtered versions of it (`lib/scan/dot_print.dart`). A date without a year, as on eggs, is accepted only directly after a keyword such as "haltbar bis". The app then adds the nearest matching year and says so before the user confirms.

## Offline Operation

The app works without a connection for storing and consuming items, for the shopping list and for the list of expiring items. There is no `/sync` API:

-   Bookings wait on the phone and are sent later with their original `client_operation_id`, for each product in their original order. A lost answer therefore never books twice.
-   The last known products, stock, locations and shopping list stay readable. The app shows how old they are and includes waiting bookings.
-   The expiring items and the counts on the start page are calculated from the last known stock with the current date. Counts that only the server knows are left out. The recipe prompt needs a connection.
-   Ticking an item on the shopping list waits in the same queue as the bookings, so it never arrives after a later intake of the same product by the same phone. Only the last state per product is kept. If another phone stored the product in the meantime, the tick is dropped. The app recognizes this by `added_at` of `GET /inventory` (FoodStock 1.0.5), so only while some of it is left: if everything was consumed again, the old tick still counts. The tick is also dropped if the product is no longer on the list.
-   On an unmetered network, product images are loaded in advance, one after the other and behind visible ones. Images of products in stock or on the shopping list come first. The limit stays at 50 MB. On mobile data, only visible images are loaded.
-   The server stays the authority. If it rejects a waiting booking, the booking stays visible with the reason. The user sends it again or discards it.
-   Waiting bookings belong to one server and are never sent to another one. If a different user signs in, the app asks first.
-   Administration, such as users, stock corrections, barcodes, merging products and changing a product image, needs a connection, and so do maintenance tasks.

## Navigation

The bottom bar has four targets: start, scan, stock and options. The start page shows the counts, and each of them opens its list. Expiring items, the shopping list and the storage locations are reached only from there. The list of all products, including those without stock, is opened from the options.

## Languages

From 0.6.0 the app speaks German, English, Spanish, French, Italian, Japanese, Korean and Dutch. The language is chosen
in the options or on the login page, where each one is listed with its flag and its own name. It applies at once. Without
a choice the app follows the phone, and uses English if the phone is set to any other language.

-   The app sends its language as `Accept-Language` with every request to the backend, also for images and for waiting
    entries. Backends before 1.0.8 ignore it and answer in German.
-   Dates are written as usual in each language, in English with the name of the month (`2 Jan 2027`).
-   The default unit `Stück` is translated on the screen only. It is stored and sent unchanged.
-   Names, reasons and units that somebody typed in are never translated. Fixed reasons of the backend and the three
    buttons for a correction (`Nachgezählt`, `Weggeworfen`, `Verschenkt`) are stored in German and translated on the
    screen.
-   Reading best before dates does not depend on the language of the app.

No native speaker has checked the translations yet.

## Recipe Suggestions

The backend writes the prompt with the current stock. The app appends the diet, the allergens and the free text chosen in the options. These choices stay on the phone and are never sent to the backend.
