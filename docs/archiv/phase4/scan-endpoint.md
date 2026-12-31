HEP-1 Scan-Service: GET /scan/{barcode}
- Lokal: Barcode-DB-Abfrage (Product.barcode)
- Fallback: openfoodfacts.org/api/v2/product/{barcode}.json
- Response: {found, source, product|suggestion}
- Auth: CurrentUser erforderlich
