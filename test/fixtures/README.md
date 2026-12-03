# Test fixtures: invoice imports (Blinkit, Instamart, Zepto)

Captured 2026-12-01 from one real order (Blinkit order 4147929743, delivered 2026-11-26).

| File | What it is | Used by |
|---|---|---|
| `blinkit_share_text.txt` | The message Blinkit puts in the share sheet for a cart | ShareTextParser tests |
| `blinkit_cart_16.html` | Real link-preview page for this cart (already in the folder; og tags are the source of truth) | OgCartParser tests |
| `blinkit_cart_ufl1fwce.preview.html` | Minimal og-tags-only version; its og:description matches `blinkit_cart_16.html` exactly | OgCartParser tests |
| `blinkit_cart_ufl1fwce.json` | Share text, preview meta, browser redirect URL, and expected parse result | Cart import tests |
| `blinkit_invoice_4147929743.expected.json` | Expected structured output of the invoice parser (no personal data) | InvoiceParser tests |
| `private/blinkit_invoice_4147929743.pdf` | The original merged tax-invoice PDF (3 pages, 2 invoices) | InvoiceParser tests |
| `private/blinkit_invoice_4147929743.layout.txt` | `pdftotext -layout` output of the PDF | Text-level parser tests |
| `private/blinkit_invoice_4147929743.raw.txt` | `pdftotext` (no layout) output | Comparing extractor behaviour |
| `instamart_invoice_248464074982005.txt` | pdfrx (on-phone) text of a Swiggy Instamart invoice (goods + fees invoice), buyer's name and address `REDACTED` | store_invoice_test, widget_test |
| `zepto_invoice_9A25AKSPC62713.txt` | pdfrx text of a Zepto invoice (34 items, annexure, Zepto Pass invoice), buyer's name and address `REDACTED` | store_invoice_test, widget_test |
| `private/instamart_invoice_248464074982005.pdf`, `private/zepto_invoice_9A25AKSPC62713.pdf` | The original PDFs | pdf_extraction_test (skips without them) |

**`private/` contains the buyer's name and delivery address. It is git-ignored; do not commit or share it.**

## Findings that the parsers must respect
- Cart "N items" counts **units**, not products: 16 units = 15 products, milk ×2.
- Cart link preview: names only, joined by `", "`. Names may contain parentheses. No qty, size or price.
- A browser following the short link lands on blinkit.com's homepage with an empty cart; the
  cart id is only in the redirect URL (`shared_cart_id`). Read the preview response, don't follow redirects.
- One PDF can hold several invoices (one per seller) for one order. Merge on `Order Id`.
- In the layout text each item row wraps: line 1 holds sr, the first 10 UPC digits, the start of the
  name and all numbers. Line 2 holds the rest of the UPC and the rest of the name, including `(HSN-xxxxxxxx)`.
- Each item is followed by a `Delivery and other charges` row (handling share). Skip it as an item.
- Names carry a pack type suffix, `(Pack)`, `(Tetra Pak)`, `(Pouch)`, but never a size.
- HSN codes are unreliable for categories (Orange Carrot 0805, Shimla Apple 0706).
- Order total = sum of invoice totals: 830.57 + 94.43 = 925.00.

## Instamart and Zepto findings
- pdfrx and PDFium give the same text with CRLF line endings; each item's HSN and numbers stay on one line.
- A wrapped name continues on the line(s) **after** the numbers: Zepto `4 Cauliflower 1 pc (Approx. 250g - … 48.0`
  then `400g)`. Instamart puts the whole name on the lines between `1.` and the numbers line.
- Instamart: the fee invoice's tax summary (`Invoice Total 69.62`) comes **before** its `TAX INVOICE` header
  in the extracted text, so it is not inside that invoice's block.
- Service lines (HSN starting `99`) are fees, not items: Instamart small-cart/delivery, Zepto Pass.
- Totals: Instamart ₹84 (₹72 + ₹12 handling) + ₹69.62 fees = ₹153.62. Zepto ₹4,237.26 + ₹1.00 = ₹4,238.26.
