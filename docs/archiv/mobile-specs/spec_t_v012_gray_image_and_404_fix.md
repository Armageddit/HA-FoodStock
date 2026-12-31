# Specification: Gray MHD Image & HTTP 404 “Produkt nicht gefunden”

## Overview

This document provides a detailed root‑cause analysis and remediation plan for two critical failures observed in the **Hermine** mobile application (worktree: `hep3/mobile`):

1. **Gray MHD image** – When capturing a MHD (Mobile HDR) photo, the resulting image appears completely gray in the debug view.
2. **HTTP 404 “Produkt nicht gefunden”** – After scanning a new barcode (product not yet registered in the backend), the app attempts to create an inventory entry with a non‑existent product ID, resulting in a 404 response.

Both issues stem from missing validation and proper initialization of the image‑capture pipeline and product‑creation flow.

---

## 1. Gray MHD Image Problem

### 1.1 Symptoms
- During MHD capture (`_captureMhdPhotoIntegrated`), the debug preview shows a uniform gray image.
- The image is saved to `/tmp/mhd_capture_<ms>.png` but the decoded PNG contains no visible pixels.
- Subsequent OCR (`_cropToRoi`) receives a valid file path but the cropped result is identical to the input (gray).

### 1.2 Root Cause Analysis

The `_cropToRoi` method performs the following steps:

1. **Read image bytes** from the temporary file (`_saveFrameImage` → `getTemporaryDirectory` → `writeAsBytes`).
2. **Decode the image** using `img.decodeImage(bytes)` from the `image` package.
3. **Calculate ROI dimensions**:
   ```dart
   final roiLeft  = (imgw * 0.10).round();
   final roiWidth = (imgw * 0.80).round();
   final roiHeight = (imgh * 0.29).round();   // ← height calculation
   final roiTop    = (imgh - roiHeight).round() ~/ 2;
   ```
4. **Crop** the image with `img.copyCrop(...)` and write the result back to the same file path.

**Potential failure points:**

| Step | Issue | Evidence |
|------|-------|-----------|
| 1️⃣  | **Image may be corrupted or extremely small** – If the camera frame is lost or the preview buffer is empty, `decodeImage` returns `null`. The code then returns the original path unchanged (line 488). |
| 2️⃣  | **Incorrect ROI height formula** – The height is computed as `imgh * 0.29`. With typical MHD resolutions (≈720×1280), this yields ≈ 400 px, which is reasonable. However, if the image is actually a tiny thumbnail (< 100 px tall), the ROI may become negative or zero, causing `copyCrop` to produce a degenerate image. |
| 3️⃣  | **No validation of decoded image** – Even when decoding succeeds, the code never verifies that the decoded bitmap contains meaningful pixel data. A completely black image passes the null‑check but still looks gray. |
| 4️⃣  | **Missing error handling for camera capture** – The scanner may return a `Uint8List` that is not a valid PNG/JPEG. The `image` package’s `decodeImage` can throw or return `null` for malformed data. |

### 1.3 Impact
- Users see a useless gray preview, breaking the MHD capture UX.
- The OCR step receives a gray image, producing no text extraction.
- The scanned product is never stored, so downstream inventory operations fail.

### 1.4 Remediation Steps

1. **Validate image integrity before decoding**
   - After reading the file, check that the byte length is non‑zero and that the first few bytes match a PNG signature (`PNG

`).
   - If invalid, discard the frame and trigger a retry.

2. **Guard against zero/negative ROI dimensions**
   - Compute `roiHeight` and `roiTop` and assert `roiHeight > 0` and `roiTop >= 0`.
   - If the image is smaller than the desired ROI, fall back to a safe crop (e.g., use the full image) or abort with a clear error.

3. **Add a sanity check after cropping**
   - After `copyCrop`, verify that the cropped bitmap is not entirely black (sum of pixel intensities > threshold).
   - If the cropped image is effectively black, log a warning and raise an error to indicate a capture problem.

4. **Improve error messaging**
   - Replace the generic “Produkt nicht gefunden” with a more descriptive message when the product lookup fails, e.g., “Das Produkt wurde nicht gefunden – bitte prüfen Sie den Barcode oder laden Sie das Produkt zuerst.“

5. **Unit test for gray image scenario**
   - Simulate a zero‑byte or corrupted PNG and verify that the app recovers gracefully (retries or shows an error dialog).

---

## 2. HTTP 404 “Produkt nicht gefunden” Problem

### 2.1 Symptoms
- After scanning a new barcode (e.g., a newly imported EAN), the UI shows “Produkt nicht gefunden – bitte Name manuell eingeben.”
- The underlying cause is that the backend **does not create the product** before trying to insert an inventory entry.

### 2.2 Root Cause Analysis

**Flow (current)**
1. User scans a barcode → `scanBarcode` → `GET /scan/{barcode}`.
2. If the barcode is unknown, the API returns `200` with `found: false` and `source: 'local'`.
3. The UI interprets this as “product not found” and proceeds to `createInventoryEntry` with a `product_id` that does not exist.
4. `POST /inventory` returns **404** (“Produkt nicht gefunden”).

**Why the product is missing**
- The `POST /products` endpoint (not shown in the truncated openapi excerpt) requires a **valid product** to exist before inventory can be created.
- The scanning flow **never creates the product** – it only retrieves existing products.
- There is no “create product from scan” step; the UI assumes the product already exists.

### 2.3 Impact
- New items cannot be added to the inventory until the user manually creates the product first (which is a poor UX).
- The app forces users to manually register every scanned item, increasing friction.

### 2.4 Remediation Steps

1. **Automatic product creation on scan**
   - Extend `scanBarcode` to call `POST /products` when `found: false`.
   - Use the barcode as the `name` or `barcode` field of the new product.
   - Generate a provisional `product_id` and return it to the UI.

2. **Idempotent product creation**
   - The `POST /products` endpoint should handle duplicate barcodes gracefully (return existing product if already present).
   - Store the created `product_id` in the scan session so the UI can proceed to inventory creation.

3. **Clear error messaging**
   - When a scan fails (e.g., barcode not recognized), show a friendly message: “Barcode nicht erkannt – Bitte den Barcode erneut scannen.“
   - Avoid the confusing “Produkt nicht gefunden” message for unknown barcodes.

4. **Add a “Create product from scan” button**
   - Provide an explicit option for users to create a new product after scanning, bypassing the automatic creation.

---

## 3. Summary of Changes

| Area | Change | File(s) | Priority |
|------|--------|----------|----------|
| **Gray MHD image** | Add PNG signature validation, ROI dimension safety checks, and sanity check after cropping. | `lib/ui/scan_page.dart` (functions `_saveFrameImage`, `_cropToRoi`) | High |
| **HTTP 404** | Modify `scanBarcode` to create a product when the barcode is unknown. | `lib/services/scan_service.dart` (add product creation) | High |
| **UX improvements** | Better error messages, retry logic for bad captures. | `lib/ui/scan_page.dart`, `lib/services/inventory_service.dart` | Medium |

---

## 4. Verification Plan

1. **Gray image test**
   - Capture a MHD photo with a known barcode.
   - Assert that the saved PNG is non‑empty and contains at least one non‑black pixel.
   - Verify that `_cropToRoi` returns a valid image (not identical to input).

2. **Product creation test**
   - Scan a brand‑new barcode (not in the database).
   - Confirm that `POST /products` succeeds and returns a product ID.
   - Immediately follow with `POST /inventory` using that ID and verify a 201 response.

3. **Regression test**
   - Ensure existing products still work correctly after the changes.
   - Verify that the UI no longer shows “Produkt nicht gefunden” for unknown barcodes.

---

*Prepared by Hermine (hermine) – 2026‑09‑24*
