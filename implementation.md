# Pantry: Blinkit grocery inventory (implementation plan)

Status: approved for implementation (decisions recorded in §11). Revised 2026-12-01: v1 imports the
**Blinkit invoice PDF** instead of the shared cart link.
Target: Android first (Flutter, existing `testapp` project, Dart ^3.14)

## 1. Goal

Keep a running grocery inventory on the phone, filled from what is ordered on Blinkit.
You download the order's invoice PDF from Blinkit and upload it into the app. The app reads every
line (product, quantity, price), adds each item to the inventory with an estimated expiry, and tells
you what to use soon and what to re-order.

### In scope (v1)
- Uploading a Blinkit invoice PDF with an in-app file picker ("Import invoice").
- Inventory with quantity **and unit** (pc, g, kg, mL, L, pack), purchase date, estimated expiry, price and status.
- Partial consumption: "used 250 g of 1 kg" lowers the remaining amount.
- Marking items used up or thrown away, and editing quantity and expiry.
- Adding an item manually.
- A "use soon" list and a daily local notification.
- A re-order list that the app suggests and you can edit, exported as a text file or a photo (§7.1).
- Offline pantry: all inventory data stays on the phone and the PDF is read on the device. The only network
  use is email OTP sign-in through our own small server function ([login_implementation.md](login_implementation.md));
  a stored session opens the app offline.
- Backup through Android Auto Backup of the SQLite DB (on by default; no in-app export).

### Out of scope (v1)
- Importing the shared cart link or message. It gives names only (see §2.3); dropped in favour of the invoice.
- Receiving the PDF through the Android share sheet (v2; the picker covers Downloads, Drive and email attachments saved to Files).
- Scanned or image-only PDFs, password-protected PDFs, and invoices from apps other than Blinkit,
  Swiggy Instamart and Zepto (those two were added on 2026-12-03, see §2.4).
- Placing orders or making payments on Blinkit.
- Barcode scanning, multiple devices and sync.
- iOS (the code stays portable, but the picker and notifications are only tested on Android).
- JSON export/import of the DB (Auto Backup covers reinstall and phone migration; revisit if needed).
- A configurable "use soon" threshold (fixed rule in §4).

## 2. What the input looks like

### 2.1 The invoice PDF (checked on 2026-12-01, order 4147929743)

How you get it: Blinkit app → Orders → the order → Download invoice (or the invoice email).
One PDF can hold **several tax invoices for one order**, one per seller (here: Zomato Hyperpure for
14 lines and Blink Commerce for 1 line). Each invoice has:

- A header: seller, `Invoice Number: C373351T27088138`, `Order Id : 4147929743`,
  `Invoice Date : 2026-11-26`, and the customer's name and address (**personal data, never stored**).
- An item table with the columns `Sr. no | UPC | Item Description | MRP | Discount | Qty. | Taxable Value |
  CGST % | CGST | SGST % | SGST | Cess % | Additional Cess | Total`.
- Item rows, each followed by a `- - Delivery and other charges` row (no UPC, no HSN code).
- A summary row: `Total <units> <taxable> … <invoice total>`, e.g. `Total 15 830.57 0.00 0.00 830.57`.
- An annexure (handling charge) and terms. Neither is needed.

Example item rows as text (line wraps inside cells become line breaks in the extracted text):

```
1 3600288010
000
New Chandramukhi Potato(Pack)
(HSN-07011000)
27.00 0.00 1 27.00 0.00 0.00 0.00 0.00 0.00 0.00 27.00
12 8901262150
064
Amul Taaza Homogenised Toned
Milk(Tetra Pak) (HSN-04012000)
80.00 0.00 2 160.00 0.00 0.00 0.00 0.00 0.00 0.00 160.00
1 8904043904
061
Tata Sampann High In Fibre Poha
(Thick)(Pouch) (HSN-19041020)
117.00 24.00 1 88.57 2.50 2.21 2.50 2.21 0.00 0.00 93.00
```

Things to notice:
- The **UPC wraps** across lines ("3600288010" + "000") and is 12–13 digits long.
- The name ends with a **pack type** in parentheses ("(Pack)", "(Tetra Pak)", "(Pouch)"), and sometimes has none
  ("Organically Grown Green Cucumber"). The name itself can contain parentheses ("Sweet Lime (Mosambi)(Pack)",
  "Poha (Thick)(Pouch)").
- The HSN code (tax category) appears as `(HSN-07011000)` or `(HSN07061000)`, and the next number can follow with no space.
- **Qty is the number of packs** (milk: 2). Names carry **no weight or volume**, so the size of one pack still
  comes from the catalog (§6) and is fixed on review, where the edit is remembered.
- The order total is the sum of the invoice totals: 830.57 + 94.43 = **₹925.00**. Units: 15 + 1 = **16**.
  (This matches the shared cart's "16 items worth ₹925": its 16th item was the second milk.)

### 2.2 What this means for the design
1. Every line gives the name, UPC, packs, MRP, discount and the amount paid, so **an import is complete**:
   no "missing items" guesswork.
2. The UPC is a stable product key. Re-buying the same product finds it by UPC, even if Blinkit renames it.
3. Purchase date = the invoice date, not the upload date, so uploading a few days late keeps expiries right.
4. The order is identified by `Order Id`, and each invoice by its `Invoice Number` (duplicate check, §5).
5. Each invoice's summary row gives a built-in check: the parsed packs must add up to its `Total <units>`.
   A mismatch means a row was not read and the review screen says so.
6. The layout is not a stable contract. The parser must fail softly: if extraction or parsing fails, the review
   screen opens with whatever was read plus "Couldn't read this invoice. Add items manually".
7. Delivery, handling and tax are part of the invoice total but not items. They are not stored per item.

### 2.3 Why not the shared cart link (kept for the record)
The link (`link.blinkit.com/bln/…`) returns a redirect page into the Blinkit app with only Open Graph tags:
"16 items in cart" and 15 comma-separated names. It has no quantities and no prices, and there is no public
endpoint for the cart. The saved page `test/fixtures/blinkit_cart_16.html` is no longer used by v1.

> **Task 0 (before coding the parser):**
> 1. Add the PDF text package (§3) and print the extracted text of
>    `test/fixtures/private/blinkit_invoice_4147929743.pdf`. Confirm it matches §2.1 (row order, wrapped UPC,
>    numbers on one line). If it differs (for example, cells come out column by column), adjust §5 or switch to
>    the fallback package.
> 2. Save that text, with the "Invoice To" block (name, address, pin code) replaced by `REDACTED`, as
>    `test/fixtures/blinkit_invoice_4147929743.txt`. Parser tests use this text file, so they are pure Dart and
>    contain no personal data. The PDF stays in `test/fixtures/private/` (git-ignored).
> 3. Collect 1–2 more invoices if possible: one with a single seller, and one with a weighed item or a discount.

### 2.4 Instamart and Zepto invoices (added 2026-12-03)

`InvoiceParser.parse` detects the store from the text and hands it to
`InstamartInvoiceParser` or `ZeptoInvoiceParser` (`lib/domain/store_invoice_parsers.dart`); everything after
parsing (review, duplicate check, save) is shared. The order's `source` is `instamart_invoice` / `zepto_invoice`.
Checked on one real invoice each (fixtures in `test/fixtures/`, see its README).

| | Instamart (order 248464074982005) | Zepto (order 9A25AKSPC62713) |
|---|---|---|
| Detected by | `Date of Invoice` + `Description of Goods` (or "instamart") | `Order No :` + `Item & Description` (or "zepto") |
| Invoices in the PDF | goods (seller, e.g. PJTJ Technologies) + Swiggy fees (small cart, delivery) | goods (e.g. Commodum Groceries) + annexure + services (Zepto Pass) |
| Row | `Sr. Description Qty UQC HSN Taxable Discount Net CGST% CGST SGST% SGST Cess% Cess AddCess Total` | `Sr Description HSN Qty Rate Disc% Taxable CGST% SGST% CGST SGST Cess CessAmt Total` |
| Amounts | whole rupees ("72") | one or two decimals ("58.0", "51.79") |
| UPC | none (products match by name) | none |
| Self-check | item rows vs `Invoice Value` | item rows vs `Item Total` |
| Order total | goods `Invoice Value` + handling fee + fee invoice `Invoice Total` | each invoice's `Invoice Value` |

- In PDFium's text the HSN and numbers of a row are on one line, but a long name wraps and its tail comes on
  the line(s) after the numbers. Rows are anchored on their numbers and the lines between two rows are split
  at the next serial number.
- Lines with a service code (HSN/SAC starting `99`: delivery, small-cart fee, Zepto Pass) are paid but are not
  items. They count in the order total, as Blinkit's delivery charges do.
- Zepto names carry a size ("Organic Tomato 500 g", "Pomegranate 2 pcs"), which the review screen uses as the
  pack size. A trailing weight range "(Approx. 350g - 450g)" is dropped from the name.

## 3. Architecture

```
File picker ──► InvoiceImporter ──► ReviewScreen ──► Repository ──► SQLite (drift)
                   │  ├─ PdfTextExtractor (PDF bytes → text, per page)
                   │  └─ InvoiceParser (text → invoices → lines; pure Dart)
                   └─ Catalog (name → category, shelf life, storage, pack size)

Repository ──► InventoryScreen / UseSoonScreen / ReorderScreen / OrdersScreen
Repository ──► ReminderService (daily notification)
```

Layers: `data/` (drift DB and DAOs), `domain/` (models, parser, catalog, status rules),
`features/` (screens and providers), `services/` (PDF extraction, notifications).
State management: Riverpod.

### Packages (pin the latest stable versions at implementation time)
| Purpose | Package |
|---|---|
| Picking the PDF | `file_picker` (restrict to `pdf`) |
| PDF text extraction | `pdfrx` (PDFium on device; confirm its text output in Task 0). Fallback: `syncfusion_flutter_pdf` (needs the free Syncfusion community licence) |
| Local database | `drift`, `drift_flutter`, `sqlite3_flutter_libs`, dev: `drift_dev`, `build_runner` |
| State | `flutter_riverpod` |
| Notifications | `flutter_local_notifications`, `timezone`, `flutter_timezone` (device time zone name) |
| Dates and formatting | `intl` |
| IDs | `uuid` |
| Sending the re-order list out (text, `.txt`, `.png`) | `share_plus` |

| Sign-in (email OTP) | `http`, `flutter_secure_storage` (see [login_implementation.md](login_implementation.md)) |

No `html` or share-intent packages: apart from sign-in, v1 makes no network calls, and it receives no shares.

UI uses Flutter's own `package:flutter/material.dart` (Material 3). The unused `material_ui`
package has been removed from `pubspec.yaml`; run `flutter pub get` to refresh `pubspec.lock`.

## 4. Data model (drift)

**orders**
| column | type | notes |
|---|---|---|
| id | text PK | uuid |
| source | text | `blinkit_invoice` or `manual` |
| external_order_id | text? unique | Blinkit `Order Id` (4147929743) |
| invoice_numbers | text | comma-separated invoice numbers imported for this order |
| item_units | int? | sum of packs over all invoices (16) |
| total_amount_paise | int? | sum of invoice totals (92500) |
| ordered_at | datetime | invoice date (editable) |
| imported_at | datetime | upload time |

No raw text, name or address is stored. To re-parse, upload the PDF again.

**products** (one row per distinct product, reused across orders)
| column | type | notes |
|---|---|---|
| id | text PK | |
| upc | text? unique | from the invoice; null for manual items (SQLite allows many NULLs) |
| name | text | display name, pack type stripped ("Sweet Lime (Mosambi)") |
| match_key | text unique | lowercase, punctuation and size stripped (§5); used when there is no UPC |
| category | text | dairy, vegetable, fruit, egg, staple, bakery, other |
| shelf_life_days | int | from the catalog, overridable per product |
| storage | text | fridge, pantry, counter |
| is_staple | bool | candidate for the re-order list |
| default_qty | real | size of **one pack**, from the catalog, overridable (e.g. 500) |
| default_unit | text | from the catalog, overridable (e.g. `ml`) |

**stock_batches** (one row per invoice line, which keeps FIFO and per-batch expiry)
| column | type | notes |
|---|---|---|
| id | text PK | |
| product_id | FK | |
| order_id | FK? | null when added manually |
| packs | int | invoice Qty (2 for the milk) |
| quantity | real | packs × the product's pack size, in `unit` |
| unit | text | `pc`, `g`, `kg`, `ml`, `l`, `pack` |
| remaining | real | starts = quantity; lowered by partial use (same unit) |
| price_paise | int? | the line's Total (what you paid, after discount and tax) |
| purchased_at | datetime | invoice date |
| expires_at | datetime | local date of purchased_at + shelf_life_days, stored as local midnight; editable |
| state | text | `active`, `used`, `wasted` |
| closed_at | datetime? | when marked used or wasted |

Unit rules: g↔kg and ml↔l convert (×1000); `pc` and `pack` don't convert. Totals for a product are
shown in its default unit, e.g. "1.5 kg" across two batches. Batches whose unit can't convert to the
default are listed separately: "1.5 kg + 1 pack". A batch closes as `used` when `remaining` reaches 0.

**Consumption (FIFO):** "Use some" on a product takes the amount from the active batch that expires
first (converted to that batch's unit), carries any leftover into the next batch, and closes each
emptied batch as `used`. Using more than the total remaining closes all active batches. Swipe
used/wasted on a product closes all its active batches; per-batch actions live on Item detail.

Derived (computed, not stored): days left = whole local days from today to `expires_at`.
status = `expired` (days left < 0) / `use_soon` (days left ≤ max(1, 25% of shelf life), so 2-day milk
is `use_soon` only on its last day, 120-day poha from 30 days out) / `fresh`. Expired batches stay
`active` until marked used or wasted.

## 5. Parsing rules

**PdfTextExtractor** (thin wrapper over the PDF package)
- Returns the text of every page in reading order. Throws a typed error for an encrypted, empty or
  image-only PDF (no text on any page). The importer turns that into "Couldn't read this PDF".

**InvoiceParser** (pure Dart, unit-tested on the redacted text fixture)
1. Collapse all whitespace (including line breaks) to single spaces.
2. Split into invoices at each `Tax Invoice` heading. Reject the file as "Not a Blinkit invoice" when no
   block has an `Order Id`.
3. Per invoice, read the header:
   - `Invoice Number:\s*(\S+)`
   - `Order Id\s*:\s*(\d+)`
   - `Invoice Date\s*:\s*(\d{4}-\d{2}-\d{2})`
   All invoices in one PDF must share the Order Id. If they don't, import only the first order and warn.
4. Item rows. Anchor on the HSN code and read the numbers after it:
   ```
   (?<!\S)(\d{1,3}) ([\d ]+?) ([A-Za-z].*?) ?\(HSN-? ?(\d{8})\) ?(\d+\.\d{2}) (\d+\.\d{2}) (\d+) (\d+\.\d{2})(?: \d+\.\d{2}){6} (\d+\.\d{2})
           sr     upc digits  description        hsn               MRP          discount     qty  taxable     6 tax cols   total
   ```
   - `(?<!\S)` makes the row number start after a space, so neither the "41" of a preceding "0.41" charge
     nor the "26" of "2026-11-26" is read as a row number (both happened without it).
   - Checked on 2026-12-01 against the invoice text (Python `re`; Dart `RegExp` supports the same syntax):
     15 lines, 16 units, ₹925.00, UPCs of 12–13 digits.
   - A description that contains `Delivery and other charges` means a row was merged into the next; drop that
     match and let the self-check (step 6) report the missing units.
   - **UPC:** join the digit groups after `Sr. no` until there are at least 12 digits, and never more than 14.
     This stops a name that starts with a number ("24 Mantra Atta") from being swallowed into the UPC.
   - **Name:** if the description ends with a parenthesised pack type (`Pack`, `Pouch`, `Tetra Pak`, `Packet`,
     `Bottle`, `Box`, `Jar`, `Can`, `Bag`, case-insensitive), strip that last group only.
     "Sweet Lime (Mosambi)(Pack)" → "Sweet Lime (Mosambi)". Unknown parenthesised text is kept.
   - **Money:** parse with no floating point. "830.57" → 83057 paise.
   - `Delivery and other charges` rows have no HSN, so the pattern skips them.
5. Summary row per invoice: `Total (\d+) (\d+\.\d{2})(?: \d+\.\d{2})* (\d+\.\d{2})` → units and invoice total.
   It must start with an integer, so the annexure's `Total 12.570 …` is not matched.
6. **Self-check:** for each invoice, the sum of parsed packs must equal its summary units. On a mismatch the
   review screen shows "Invoice C373351T27088138: read 14 of 15 units. Add the rest manually."
   Order total = sum of invoice totals; order units = sum of summary units.

The test suite pins the expected result for the fixture: 15 lines, 16 units, ₹925.00, Order Id 4147929743,
date 2026-11-26, milk packs = 2, poha paid ₹93.00.

**Duplicate import check** (InvoiceImporter, before the review screen)
- Look up the Order Id. If the order exists and already has every invoice number in the PDF, show
  "Already imported on <date>" with **Open order** / **Cancel** (no import-again: the same invoice is the same purchase).
- If the order exists but some invoice numbers are new (the invoices were uploaded separately), import only
  the new invoices' lines into that order and add their numbers and totals to it.

**Product matching**
- Match by UPC first. Otherwise match by `match_key`, and store the UPC on the matched product if it had none.
- Otherwise create the product from the catalog (§6).

**Name normalisation** (for match keys and manual items)
- Collapse whitespace and keep the original casing for display.
- Size extraction (case-insensitive): `(\d+(?:\.\d+)?)\s*(kg|g|gm|ml|l|ltr|litre|pc|pcs|pieces?)\b` → quantity and unit,
  removed from the match key (so "Amul Taaza 500 ml" and "Amul Taaza 1 L" are one product).
  Unit aliases map to the stored units: gm→g, ltr/litre→l, pcs/piece(s)→pc.
  Invoice names usually carry no size; this mainly serves manual entries.
- Match key = lowercase, punctuation stripped.

## 6. Catalog (shelf life and pack size)

A bundled `assets/catalog.json` with keyword rules, matched first-hit-wins on the match key.
Keywords match **whole words or whole phrases** only (word boundaries), never substrings, so "rice"
does not hit "price" and "egg" does not hit "eggplant". Specific entries go **before** generic ones
(ketchup, coconut milk and milk bread come before tomato and milk; sweet potato before potato).
`qty` and `unit` are the size of **one pack**; the batch quantity is packs × that size.

```json
[
  {"keywords": ["ketchup", "sauce", "puree"], "category": "other", "days": 90, "storage": "fridge", "qty": 1, "unit": "pack"},
  {"keywords": ["coconut milk"], "category": "other", "days": 180, "storage": "pantry", "qty": 1, "unit": "pack"},
  {"keywords": ["bread", "bun", "pav"], "category": "bakery", "days": 4, "storage": "counter", "qty": 1, "unit": "pack"},
  {"keywords": ["milk", "taaza", "toned"], "category": "dairy", "days": 2, "storage": "fridge", "staple": true, "qty": 1, "unit": "l"},
  {"keywords": ["egg", "eggs"], "category": "egg", "days": 21, "storage": "fridge", "staple": true, "qty": 6, "unit": "pc"},
  {"keywords": ["banana", "yellaki"], "category": "fruit", "days": 4, "storage": "counter", "qty": 6, "unit": "pc"},
  {"keywords": ["tomato", "tomatoes"], "category": "vegetable", "days": 6, "storage": "counter", "staple": true, "qty": 500, "unit": "g"},
  {"keywords": ["sweet potato"], "category": "vegetable", "days": 10, "storage": "counter", "qty": 500, "unit": "g"},
  {"keywords": ["potato", "potatoes"], "category": "vegetable", "days": 21, "storage": "pantry", "staple": true, "qty": 1, "unit": "kg"},
  {"keywords": ["poha", "rice", "atta", "dal"], "category": "staple", "days": 120, "storage": "pantry", "qty": 500, "unit": "g"}
]
```

Starting entries for the current order: milk, carrot, tomato, raw papaya, eggs, sweet potato,
green chilli, banana, cucumber, capsicum, apple, potato, mosambi, cauliflower and poha.
The default for no match is `other`, 7 days, 1 `pack`. Any change you make to a product's shelf life or
pack size is saved on that product and wins over the catalog.

The invoice's HSN code is **not** used for the category: in the checked invoice, carrot is filed under
08051000 (citrus) and apple under 07061000 (root vegetables).

## 7. Screens

The app has three tabs: **Today · Pantry · Shop**. Orders, Stats and Settings open from them as pages
(Settings from the gear on Today, Stats from Today, Orders from Pantry). The older five-tab layout
(Inventory · Re-order · Orders · Stats · Settings) and its Settings switch were removed on 2026-12-03.

1. **Today (home)**: what needs using soon, with Used / Wasted and Undo; what is running out, with a link to Shop;
   Import invoice and add-item actions.
   **Pantry**: everything in stock, with search, a category filter and sort; per-item menu for "Use some" (¼, ½,
   custom amount), used up, wasted and edit. Opens Orders.
2. **Import review** (opened after picking a PDF):
   - An "Already imported" banner when the duplicate check (§5) hits.
   - Order header: Order Id, invoice date, units (16) and total (₹925.00).
   - One row per invoice line: name, packs × pack size ("2 × [1] [l]"), category chip, price paid.
     Editing the pack size or unit updates the product's default, so the next invoice gets it right
     (shown as "Remember for <product>").
   - A self-check banner when an invoice's units don't add up (§5), with **+ Add item**.
   - A Save button. Save creates one order and one batch per line.
3. **Item detail**: batches with dates and prices, plus edits to expiry, qty, pack size, shelf life and the staple flag.
4. **Shop** (the re-order list): staples with no active batch, plus items finished in the last 14 days.
   Add or remove items and edit packs. Tick items off as they go into the cart. Bottom bar: "Find all on
   <store>", then Copy / Photo / Text exports (§7.1).
5. **Orders**: past imports with date, units and total. Opening one shows its lines and prices. An order can be deleted
   (which deletes its batches).
6. **Settings**: reminder time (default 9:00), a notifications on/off switch, the signed-in email and Sign out.

### 7.1 Re-order list export (getting the list back into Blinkit)

**What Blinkit accepts (researched 2026-12-01):** Blinkit has **no confirmed way to upload a shopping list**,
neither a file nor a photo. There is no official announcement or help page, only a third-party design case study
proposing a "Smart Cart" from a photo of a handwritten list. There is no public API for carts, and the website
answers automated requests with 403. Competitors show where this is heading: Swiggy Instamart's "Shopping List"
(since Oct 2024) scans a photo of a written or typed list, or accepts a typed or pasted list. So the export is built
for the inputs these features use (a **clean photo of a list** and **plain text**) and needs no Blinkit-specific format.

**Task 0b (on the phone, 5 minutes):** open the current Blinkit app and look for a list, scan or upload option
(home screen, search bar, camera icon). Record what it accepts: photo, pasted text, or nothing. Then adjust the
default export below.

**The list content** (one `ReorderExporter.toLines()`, used by every format; pure Dart, unit-tested):
- One item per line: `<name> × <packs>`, e.g. `Amul Taaza Homogenised Toned Milk × 2`.
- The name is the **last invoice name** for that product (Blinkit's own catalog name, so its search finds it),
  with the pack type stripped. Manual items use their typed name.
- No prices, brands-only shortcuts, emoji or bullets: OCR and search both work best on plain lines.
- Header line `Pantry re-order, <date>`; only unticked items.

**Formats** (Copy / Photo / Text at the bottom of the Shop tab, through the Android share sheet):
1. **Photo (`.png`)**: the list drawn as black text on white, large font (≥ 28 px), one item per line, generous line
   spacing, no background or decoration, so a list-scan feature reads it reliably. Rendered from a `RepaintBoundary`
   with `toImage()` (Flutter, no package). Long lists are split into several images of up to 15 lines each.
   Share it to the gallery or straight into an app that accepts photos.
2. **Text file (`.txt`)**: the same lines, UTF-8, saved through the share sheet (Files, Drive, WhatsApp).
3. **Copy text**: the same lines on the clipboard, for pasting into a list feature or a chat.

**Until Blinkit accepts a list**, the Shop tab is the working path: tap an item's store button to search it in
the store (the name is also copied), add it to the cart, come back and tick it off. Ticked items stay ticked until the list is
exported again or the next invoice import restocks them.

**Shop on Blinkit or BigBasket (added 2026-12-03).** The Re-order/Shop list has a "Shop on Blinkit | BigBasket"
switch (saved in `app_settings.shop_store`). Per item, the store button opens the store's search
(`blinkit.com/s/?q=…`, `bigbasket.com/ps/?q=…`) in its app if installed, else the website. For the whole list,
Blinkit gets a shared PDF ("Find items"); BigBasket has no file import, but its in-app **Shopping List** takes a
pasted list ("Use comma or press enter to separate"), so Pantry copies the names one per line (commas inside a name
become spaces), explains the step, and opens the BigBasket app. Apps: `com.bigbasket.mobileapp`, then
`com.bigbasket.bbinstant`. BigBasket invoices can't be imported yet, so the "Got your order? Import invoice" banner
shows for Blinkit only.

**Not in v1:**
- A deep link that opens Blinkit search for an item. Blinkit's web search URL could not be checked (403) and its
  app scheme (`grofers://`) is undocumented. Try it on the phone in Task 0b; if a search link opens the app reliably,
  add a "Search in Blinkit" action per item.
- Building the cart automatically. The only route is unofficial browser automation of the Blinkit site with your
  phone login (a community "Blinkit MCP" project does this). It breaks without warning and risks Blinkit's terms.

## 8. Android integration

- File picking uses the system document picker through `file_picker`; no storage permission is needed.
  Read the picked file's bytes once, parse in memory, and don't keep a copy.
- Run extraction and parsing off the UI thread (`compute`/isolate) with a progress indicator.
- Permissions: `POST_NOTIFICATIONS` (requested at runtime on Android 13+) and
  `RECEIVE_BOOT_COMPLETED`, plus the `flutter_local_notifications` receivers
  (`ScheduledNotificationReceiver`, `ScheduledNotificationBootReceiver`) in the manifest so
  scheduled notifications survive a reboot. `INTERNET` is in the release manifest for sign-in only.
- `android/app/build.gradle(.kts)`: enable core library desugaring (required by `flutter_local_notifications`).
  Check `minSdk` against what `pdfrx` requires.
- Notifications: since expiry dates are known in advance, schedule **7 one-shot notifications**
  (one per day at the reminder time), each with that day's precomputed list, e.g.
  "3 items to use today: Milk, Banana, …". Days with nothing to use get none.
  Cancel and reschedule all of them on app open, after each import and after any inventory change.
  This stays correct without a background worker; if the app is not opened for 7 days the reminders stop.
- Use `AndroidScheduleMode.inexactAllowWhileIdle` so `SCHEDULE_EXACT_ALARM` is not needed
  (a few minutes' drift is fine). Get the local zone with `flutter_timezone` and set it in `timezone`.
- Backup: keep `allowBackup` at its default (true) so Auto Backup includes the drift DB file.

## 9. Milestones

| # | Milestone | Done when |
|---|---|---|
| M0 | Fixtures and project setup | Task 0 done (extracted text checked, redacted `.txt` fixture saved), packages added, app builds on a device |
| M1 | Parser and catalog | Unit tests pass for InvoiceParser on the fixture (§5 pinned result), the self-check, and catalog matching |
| M2 | Database and repository | drift schema, DAOs and repository tests (import → batches → status, UPC matching, FIFO consumption, duplicate detection) |
| M3 | Import and review screen | Picking the private invoice PDF on a device shows 15 lines, 16 units, ₹925.00 and the date 2026-11-26 with no self-check banner; saving creates one order with 15 batches; picking it again shows "Already imported" |
| M4 | Inventory screen and actions | Statuses are correct, swipe used/wasted works, "use some" lowers remaining FIFO in the right unit, the manual add works |
| M5 | Re-order and orders screens | Re-order shows staples that ran out; exporting gives a readable `.png`, a `.txt` and clipboard text with the same lines; orders history lists imports with totals |
| M6 | Notifications and settings | Reminders fire at the set time with that day's items, survive a reboot, and update after an inventory change |
| M7 | Polish | Empty and error states (not a PDF, not a Blinkit invoice, image-only PDF), app icon and name |

## 10. Testing

- **Unit**:
  - InvoiceParser on `test/fixtures/blinkit_invoice_4147929743.txt`: two invoices merged into one order; the
    wrapped UPC ("3600288010 000" → "3600288010000", 12- and 13-digit UPCs); pack-type stripping, including
    "Sweet Lime (Mosambi)(Pack)", "Poha (Thick)(Pouch)" and the cucumber with no pack type; HSN with and
    without a dash; the discounted, taxed poha line (₹93.00); delivery rows skipped; the annexure `Total` ignored.
  - The self-check: the fixture with one item row deleted reports "read 14 of 15 units".
  - A name starting with digits ("24 Mantra Atta") keeps its digits.
  - Unit conversion and size extraction from names; catalog matching (whole words: "Tomato Ketchup",
    "Coconut Milk", "price" must not hit tomato/milk/rice; "Sweet Potato" before "Potato"; case-insensitive sizes "1 L", "500 ML").
  - The status calculation across date boundaries and at 11 pm vs 1 am (an injected clock), and the 7-day
    notification schedule builder.
  - `ReorderExporter.toLines()`: last invoice name used, pack type stripped, `× packs`, ticked items left out,
    split into 15-line pages for images.
- **Repository**: in-memory drift. Importing the fixture twice is flagged as a duplicate. Importing the second
  invoice of an order on its own adds to the existing order. Re-buying a product with the same UPC but a
  new name adds a batch to the same product. FIFO "use some" across two batches in different
  units (500 g + 1 kg, use 700 g) closes the first batch and leaves 800 g.
- **Widget**: the review screen with the parsed fixture (pack-size edit remembered), and with a self-check banner.
- **Manual on device**: picking the invoice from Downloads and from Drive, a non-PDF and a non-Blinkit PDF,
  airplane mode (works fully), reminders after a reboot. The exported `.png` scanned by a list-scan feature
  (Blinkit if Task 0b finds one, otherwise Instamart or Google Lens) reads every line correctly.

## 11. Risks and open questions

| Risk / question | Mitigation / decision needed |
|---|---|
| Blinkit changes the invoice layout | The per-invoice units self-check catches missed rows; failures fall back to manual entry. Add each new layout as a redacted text fixture |
| The PDF package extracts text in a different order than §2.1 | Checked in Task 0 before any parser code. Fallback package listed in §3 |
| Pack sizes are not on the invoice (only "(Pack)") | Catalog default per pack; an edit on review is remembered on the product, so each product is fixed once |
| Personal data in the invoice (name, address) | Never stored or logged. Tests use a redacted text fixture; the PDF stays in git-ignored `test/fixtures/private/` |
| The same invoice uploaded twice doubles stock | **Decided:** duplicate check on Order Id and invoice numbers (§5) |
| Daily reminder shows stale items | **Decided:** 7 precomputed one-shot notifications, rescheduled on every change (§8) |
| Data loss on reinstall or new phone | **Decided:** Android Auto Backup of the DB; no in-app export in v1 |
| Shelf-life estimates are rough | Editable per product, and the edit is remembered |
| Blinkit may not accept an uploaded list | **Researched 2026-12-01:** no confirmed Blinkit list upload. Export plain text and a clean photo (§7.1) so it works with any list-scan or paste feature; manual search-and-tick until then. Check the app in Task 0b |
| Cart-link import | **Decided (2026-12-01):** dropped from v1; it can't give quantities or prices (§2.3) |
| `material_ui` dependency in pubspec | **Decided: removed.** Imports switched to `flutter/material.dart` |
| App name | **Decided: Pantry** (Android label updated) |

## 12. v2 ideas (not planned)
- Receiving the invoice PDF through the Android share sheet (from Gmail or WhatsApp) instead of the picker.
- A per-item "Search in Blinkit" link, if Task 0b finds a search deep link that works.
- A direct "send list to Blinkit" if Blinkit ships a list-upload feature or a public or official agent (MCP) integration.
- Monthly spend by category (prices are already stored per batch).
- Waste report ("₹ thrown away this month", from wasted batches' `price_paise`).
- Home-screen widget with "use today" items.
