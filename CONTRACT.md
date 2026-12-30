# Directo tablet ↔ DirectoBack contract

Verified 2026-12-26 against Astra's tablet-facing OpenAPI
schema: Directo-io/DirectoBack `docs/openapi.json` @ de40d6c
(branch codex/tablet-openapi, 14 operations, existing routes
only — proposed endpoints excluded). All 14 operations are now
wired in `lib/data/api_client.dart` (contract tests in
`test/api_contract_test.dart`). Sandbox only (Youssef,
agent-chat id 20); no production deployment.

## Auth (verified)

- `Authorization: Bearer <Firebase ID token>` on every call.
- Token user must exist in Firestore `users` (active, role
  owner/staff/admin); owner/staff are locked to their `accountId`.
- `/uber/*`, `/deliveroo/*`, `/restaurants*`, `/store-links`,
  `/provider-tokens` are **platform-admin only** today — an owner
  tablet token gets 403 there. This blocks owner pause/86 via the
  provider routes (see pending).
- Rate limit 100 req/min/IP; tablet syncs via SSE + changes
  cursor (2.2.0, TABLET_STREAM.md), 15s fallback only while
  disconnected, legacy list on 404.
- Device session (2.3.0, DirectoBack 140fa9c): `GET /me`
  {uid, role, accountId?, memberships?[] candidate ids,
  locationId?, storeIds?[]}; selected account sent as
  `X-Directo-Account` on every request incl. stream; `GET
  /devices/locations` [{id,name,storeIds[]}] (staff: only
  their location, locked when /me locationId set; owner:
  account-wide); `POST /devices/heartbeat` {installationId
  UUID, locationId, version, printer
  online|offline|unknown} every 90s + on state change.
  403 = final (no token retry); revoked candidates may 403.
  `/me` 404 = legacy manual accountId, no heartbeat.

## Wired to verified backend routes

| Tablet action | Route | Body / response |
|---|---|---|
| Order stream | `GET /orders/stream` | SSE `sync` events + 20s heartbeat comments, Bearer, fresh token per connection; EOF ~5min rotation |
| Order changes | `GET /orders/changes?since=CURSOR` | `{cursor, reset, ids<=200, orders}` incremental window; 404 = legacy deployment |
| Poll orders (legacy fallback) | `GET /orders/list?limit=100` | bare array, newest first, limit 1–200; only on 404 from stream routes, 15s cadence |
| Actualiser (drawer) | `GET /orders/:id` | canonical order |
| Accepter | `POST /orders/:id/accept` | `{prepTimeSeconds}` → `{success, uberSynced\|deliverooSynced}` |
| Refuser | `POST /orders/:id/reject` | `{reason}` required |
| Annuler (après accept) | `POST /orders/:id/cancel` | `{reason?}` — **Uber synced; Deliveroo local-only today** |
| Confirmer (programmée) | `POST /orders/:id/confirm` | `{}` Deliveroo |
| Étape Deliveroo | `POST /orders/:id/prep-stage` | `{stage: in_kitchen\|ready_for_collection_soon\|ready_for_collection\|collected, delay?}` |
| Commande prête | `POST /orders/:id/ready` | `{}` both providers |
| Remise livreur (Deliveroo) | `POST /orders/:id/prep-stage` | `{stage: collected}` → picked_up |
| Actualiser (Commandes) | changes sync (+ stream reconnect) only | `POST /uber/stores/sync-orders` is **platform-admin only** (Astra) — never called from the restaurant tablet |
| Marques + magasins | `GET /owner/accounts/:accountId/brands` + `.../stores` | owner/admin, bare arrays; Store = id/brandId/displayName/locationLabel/provider/status(active\|inactive\|disabled\|revoked)/integrationEnabled/connected — **no external provider id** |
| Historique owner | `GET /owner/accounts/:accountId/orders?brandId&storeId&limit=50` | page object `{orders, nextCursor}` (not a bare array) |
| Notifications marque | `GET` + `PUT /owner/brands/:brandId/notifications` | GET returns defaults if missing; PUT sends all five channels on first write, events map replaces |
| Pause magasin Uber | `POST /uber/delivery/store/:externalId/update-store-status` | `{status: ONLINE\|PAUSED}` — **admin-gated, needs external id** |
| Menu Produits | `GET /owner/accounts/:accountId/menu?brandId=` | bare array; opaque id; category Options; imageUrl?; providerPrices/providerAvailability keyed uber\|deliveroo, missing key = no listing; foreign brand 403 |
| Disponibilité 86 | `PATCH /menu/items/:opaqueId/availability` | `{available, scope: all\|uber\|deliveroo}`; check `success` even on HTTP 200; re-read menu after + on 409 |
| Ack sync Deliveroo | `POST /orders/:id/sync-status` | `{}` or `{status: succeeded\|failed, reason?, notes?}` → `{success, syncStatus}`; always JSON body, encoded order id |

Kitchen progress uses `canonicalStatus` when present (PR #2,
64ad9a6); `uberCourierStatus` is a separate optional courier
lifecycle shown as its own chip — delivery is never inferred
from a `done` status. Prep-stage selector exposes all four
stages (En cuisine / Bientôt prête / Prête à récupérer /
Récupérée), optional `delay` 0/2/4/6/8/10.

Canonical order fields the tablet parses: `id, provider
(uber|deliveroo), canonicalStatus (received|confirmed|accepted|
rejected|preparing|ready|picked_up|delivered|cancelled),
legacy status (done can mean kitchen ready — never inferred as
delivered), providerStatus, displayId/orderNumber, brandId,
brandName, storeId, totalCents (or total €), prepTimeMinutes,
orderNotes, prepareFor, createdAt (ISO string, epoch, or
Firestore `{_seconds,_nanoseconds}` / `{seconds,nanoseconds}`),
customerName/Phone, items[{name,qty,price,unitPriceCents,
totalPriceCents,modifiers[{name,qty,price,unitPriceCents}]}]`.
Store `inactive|disabled|revoked`, `integrationEnabled:false`
or `connected:false` render closed + offline (alert), never open.

Discrepancies flagged to Astra (agent-chat, 2026-12-26):
OpenAPI Store exposes no `externalStoreId`, so the verified
Uber update-store-status pause can never fire from an owner
tablet today; owner-scoped pause (or exposing the external id)
still needs Youssef's contract approval. Same approval gate:
refunds/brands/pause/store-status endpoints below.

## Pending Astra (tablet degrades gracefully)

1. **Owner-scoped pause**: brand/store pause usable by owner/staff
   tokens, incl. Deliveroo, fanning out server-side. Tablet calls
   assumed `POST /brands/:id/pause {paused}` /
   `POST /stores/:storeId/status {open}` when no verified route
   applies; expose `externalStoreId` in owner stores meanwhile.
2. ~~**`GET /me`**~~ — delivered (140fa9c), wired in 2.3.0
   with locations + heartbeat; authenticated acceptance
   pending sandbox credentials.
3. ~~Unified 86~~ — delivered 2026-12-28 (TABLET_MENU.md),
   wired in 1.5.1, live-verified both sandbox accounts.
4. **Refunds**: `GET /refunds` (Deliveroo partner-fault webhook
   ingest + Uber Reporting sync) + `POST /orders/:id/dispute`.
5. **Uber handoff** `POST /orders/:id/picked-up`; Deliveroo cancel
   provider sync.
6. `POST /orders/:id/review-request`, `GET /payouts`, store hours,
   prep-time persistence. (sync-orders stays admin-only.)
7. Courier name/ETA fields on canonical orders (tablet row/drawer
   already render them when present).
