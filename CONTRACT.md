# Directo tablet ↔ DirectoBack contract

Verified 2026-12-26 by reading Directo-io/DirectoBack `main`
(`src/index.ts`, `src/tenancy/routes.ts`, `src/auth/middleware.ts`,
`src/orders/types.ts`). Astra to confirm/close the pending items
in agent-chat #directo. Front code: `lib/data/api_client.dart`.

## Auth (verified)

- `Authorization: Bearer <Firebase ID token>` on every call.
- Token user must exist in Firestore `users` (active, role
  owner/staff/admin); owner/staff are locked to their `accountId`.
- `/uber/*`, `/deliveroo/*`, `/restaurants*`, `/store-links`,
  `/provider-tokens` are **platform-admin only** today — an owner
  tablet token gets 403 there. This blocks owner pause/86 via the
  provider routes (see pending).
- Rate limit 100 req/min/IP; tablet polls orders every 5s.

## Wired to verified backend routes

| Tablet action | Route | Body / response |
|---|---|---|
| Poll orders | `GET /orders/list?limit=` | bare array of canonical orders, tenant-scoped |
| Actualiser (drawer) | `GET /orders/:id` | canonical order |
| Accepter | `POST /orders/:id/accept` | `{prepTimeSeconds}` → `{success, uberSynced\|deliverooSynced}` |
| Refuser | `POST /orders/:id/reject` | `{reason}` required |
| Annuler (après accept) | `POST /orders/:id/cancel` | `{reason?}` — **Uber synced; Deliveroo local-only today** |
| Confirmer (programmée) | `POST /orders/:id/confirm` | `{}` Deliveroo |
| Étape Deliveroo | `POST /orders/:id/prep-stage` | `{stage: in_kitchen\|ready_for_collection_soon\|ready_for_collection\|collected, delay?}` |
| Commande prête | `POST /orders/:id/ready` | `{}` both providers |
| Remise livreur (Deliveroo) | `POST /orders/:id/prep-stage` | `{stage: collected}` → picked_up |
| Actualiser (Commandes) | `GET /orders/list` refetch only | `POST /uber/stores/sync-orders` is **platform-admin only** (Astra) — never called from the restaurant tablet |
| Marques + magasins | `GET /owner/accounts/:accountId/brands` + `.../stores` | owner/admin; stores lack external provider ids |
| Pause magasin Uber | `POST /uber/delivery/store/:externalId/update-store-status` | `{status: ONLINE\|PAUSED}` — **admin-gated, needs external id** |
| Ack sync Deliveroo | `POST /orders/:id/sync-status` | `{}` or `{status: succeeded\|failed, reason?, notes?}` → `{success, syncStatus}`; always JSON body, encoded order id |

Kitchen progress uses `canonicalStatus` when present (PR #2,
64ad9a6); `uberCourierStatus` is a separate optional courier
lifecycle shown as its own chip — delivery is never inferred
from a `done` status. Prep-stage selector exposes all four
stages (En cuisine / Bientôt prête / Prête à récupérer /
Récupérée), optional `delay` 0/2/4/6/8/10.

Canonical order fields the tablet parses: `id, provider
(uber|deliveroo), status (received|confirmed|accepted|preparing|
ready|picked_up|delivered|rejected|cancelled), providerStatus,
displayId/orderNumber, brandId, brandName, storeId, totalCents
(or totalAmount €), prepTimeMinutes, orderNotes, prepareFor,
createdAt, customerName/Phone, items[{name,quantity,price,
unitPriceCents,modifiers}]`.

## Pending Astra (tablet degrades gracefully)

1. **Owner-scoped pause**: brand/store pause usable by owner/staff
   tokens, incl. Deliveroo, fanning out server-side. Tablet calls
   assumed `POST /brands/:id/pause {paused}` /
   `POST /stores/:storeId/status {open}` when no verified route
   applies; expose `externalStoreId` in owner stores meanwhile.
2. **`GET /me`** (uid, accountId, role) so the tablet stops asking
   for accountId in Réglages.
3. **Unified 86**: `PATCH /menu/items/:id/availability
   {available, brandId?, storeId?}` owner-scoped (provider routes
   exist but admin-gated + need menu/site ids).
4. **Refunds**: `GET /refunds` (Deliveroo partner-fault webhook
   ingest + Uber Reporting sync) + `POST /orders/:id/dispute`.
5. **Uber handoff** `POST /orders/:id/picked-up`; Deliveroo cancel
   provider sync.
6. `POST /orders/:id/review-request`, `GET /payouts`, store hours,
   prep-time persistence. (sync-orders stays admin-only.)
7. Courier name/ETA fields on canonical orders (tablet row/drawer
   already render them when present).
