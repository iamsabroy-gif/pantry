# Pantry: family sharing

Status: implemented 2026-12-03. Builds on the email sign-in in [login_implementation.md](login_implementation.md).

## 1. What it does

A family shares one pantry. What one person buys, uses or throws away shows up on every phone in the family.

- Each phone keeps the **whole pantry in its own database**, as before.
- The server (MongoDB Atlas, free 500 MB tier) stores **no pantry**. It keeps accounts, family membership,
  and **changes that haven't reached every phone yet**. A change is deleted as soon as every phone in the
  family has fetched it, or after 30 days at most.
- A new phone starts from a **one-time snapshot** carried by an invite. The server deletes it when the code
  is used, or after 7 days.
- Invites go out on **WhatsApp** from the app. Each code is for one phone.

### What is shared, and what isn't
| Shared | Per phone |
|---|---|
| Orders (imported invoices) | Reminder time and on/off |
| Products (name, category, shelf life, staple, pack size) | Shop store (Blinkit / BigBasket) and the shop switch |
| Stock batches (remaining, expiry, used / wasted) | The Shop list's ticks, manual additions and removals |
| Usage history (feeds Stats) | |

## 2. Server storage

| Collection | Holds | Size |
|---|---|---|
| `users` | email (existing) | ~150 B per person |
| `families` | id, owner, member emails, last change number | ~300 B per family |
| `devices` | phone id, family, email, last change fetched | ~150 B per phone |
| `changes` | change sets not yet fetched by every phone | usually a few KB per family; deleted once fetched; 30-day expiry index |
| `invites` | code, snapshot (gzip, base64), change number it starts from | a few KB to a few hundred KB each; one use; 7-day expiry index; at most 3 per family |
| `limits` | rate-limit counters (existing; join tries added) | tiny; expiry index |

A busy family makes maybe 20–50 edits a day at about 300 bytes each. Even if no phone synced for the full
30 days, that is under 0.5 MB per family. **500 MB covers thousands of families** (this is an estimate,
not a measurement).

## 3. API

All `POST /api/family/<action>` with JSON, signed in: `Authorization: Bearer <token from /api/otp/verify>`.
The server checks the token's signature and expiry (`verifyToken` in `_lib/otp.mjs`); 401 `signed_out` if bad.

| Action | Body | Result |
|---|---|---|
| `info` | – | `{ family: { id, owner, members, isOwner } \| null }` |
| `create` | `deviceId` | starts a family with the caller as owner; 409 `already_in_family` |
| `invite` | `deviceId, snapshot, baseSeq` | `{ code, expiresAt }`; keeps the newest 3 invites; 409 `sync_first`, 413 `snapshot_too_large` (4 MB) |
| `join` | `code, deviceId` | `{ family, snapshot, cursor }`; deletes the invite; 404 `invalid_code`, 409 `family_full` (8) / `already_in_family`; 10 tries an hour |
| `sync` | `deviceId, cursor, push[]` | `{ family, changes[], upTo, more, pushedSeq }`; 403 `not_in_family`, 410 `resync_needed` |
| `leave` | `deviceId` | leaves; the owner role passes to the next member; the last one out deletes the family |
| `remove` | `email` | owner only: removes a member and their phones |

**Sync.** `cursor` is the last change number the phone has applied, which also acknowledges everything up to
it. The server stores the pushed rows as one change set with the next number, returns up to 50 change sets
after `cursor` (minus the phone's own), and then deletes every change set that all active phones and open
invites already have. A phone idle for over 30 days no longer holds deletion back. Change numbers are
assigned in a MongoDB transaction, so they become visible in order with no gaps.

**Pushed row:** `{ t: table, id, op: 'u' | 'd', row, prev, ms, dv }`. `row` is the full row (drift JSON),
`ms` and `dv` are when and on which phone it changed, and `prev` is a stock batch's remaining amount
before the change.

## 4. The app

```
lib/sync/sync_schema.dart     # sync tables + SQLite triggers (schema v6)
lib/sync/sync_store.dart      # outbox, applying remote rows, snapshot export/import
lib/sync/family_sync.dart     # create / invite / join / leave / remove / sync rounds
lib/services/family_api.dart  # HTTP client, error messages
lib/features/family/          # controller (auto-sync) and the Family sharing screen
```

- **Recording changes:** SQLite triggers on `orders`, `products`, `stock_batches` and `consumption_events` add
  every insert, update and delete to `sync_outbox`, and stamp the row in `sync_rows` (time and phone).
  No repository method has to remember to do it. The triggers are off outside a family, and off while
  applying remote changes, so nothing is echoed back.
- **Newer edit wins:** a remote row replaces the local one only if its stamp is newer (ties broken by phone id).
  Unsent local edits that are newer survive, and reach the other phones on the next push.
- **Amounts used add up:** for a batch that is active on both phones, a remote change is applied as
  "used `prev − remaining`", whichever edit is newer. If two people use 200 g and 300 g of the same 1 kg,
  both phones end at 500 g. An unsent local edit has its `prev` adjusted so the other phone's use isn't sent
  back as its own.
- **Duplicates made offline:**
  - The same product created on two phones (same name key or UPC): every phone keeps the one with the
    smaller id and moves the other's stock and usage onto it.
  - The same invoice imported on two phones (same order number): the order with the smaller id stays; the
    other is dropped with its stock, so nothing is counted twice.
- **Joining** replaces the phone's pantry with the snapshot (the app asks first if the phone has data), then
  fetches what changed since the invite.
- **When it syncs:** at app start, when the app comes back to the foreground, every 2 minutes while it is
  open, about 4 seconds after a local edit, and from "Sync now".
- **Removed, or offline over 30 days:** the phone stops sharing and keeps its pantry. To share again, it
  needs a new invite.

### Turning it on and off (Settings → Sign-in & family sharing)
One switch covers everything that uses the server. **Off by default**: the app makes no server calls, shows no
sign-in, and no family entries.
- **Server address:** an https address ending in `/api`. Empty uses `AUTH_BASE_URL` from the build.
- **Test connection:** calls `GET /api/health` and says whether the server answered.
- **Family sharing:** opens the screen below.
- **Require sign-in to open the app:** off unless chosen; it needs a signed-in account first.
- **Turning it off while in a family** asks first, then pauses sharing. The phone stays in the family and
  keeps recording changes. They are sent when it is switched back on. After 30 days off, it needs a new invite.
- The setting is stored in the local database (`app_settings`: `online_enabled`, `server_url`,
  `require_sign_in`, schema v7).

### Screen (Settings → Sign-in & family sharing → Family sharing)
1. Signed out: what sharing is, and **Sign in with email** (the existing OTP sign-in; it closes when done).
2. No family: **Start a family** or **Join with a code**.
3. In a family: members (owner and you marked; the owner can remove others), when it last synced and how many
   changes are waiting, **Invite on WhatsApp**, **Sync now** and **Leave family**.
   - Invite opens WhatsApp with the message and code (the share sheet if WhatsApp isn't installed), then
     shows the code with **Copy message**.

## 5. Limits and known gaps
- Clock differences between phones decide "newer" for simultaneous edits to the same field. That is fine for
  a family, but a phone with a badly wrong clock can lose its edits.
- If one person marks an item used up while another uses part of it, the newer of the two wins.
- The sign-in token lasts 30 days. After that, sync shows "Sign in again" until the person signs in from
  the Family sharing screen.
- No push notifications: other phones see a change when they next sync (within 2 minutes while open).

## 6. Tests
- `server/test/family.test.mjs`: tokens, invite codes, create / invite / join, sync paging and cleanup,
  invites pinning changes, the 30-day cases, leave and remove (in-memory store).
- `test/family_sync_test.dart`: two or three phones (in-memory databases) against a fake server with the
  same rules: joining, both directions, simultaneous use, newer edit wins, undo, duplicate products and
  invoices, deleting orders, late joiners, offline edits, removal, leaving, and the v5 → v6 upgrade.
- `test/online_settings_test.dart`: the on/off switch, server address, require sign-in, the app's sign-in gate,
  and no server calls while off.
- `test/family_screen_test.dart`: the screen's states, starting a family, the WhatsApp invite, and joining
  with the replace prompt.
