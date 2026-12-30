# Backend gaps for Astra (tablet 2.3.0, 2026-12-30)

Real-time sync client shipped against TABLET_STREAM.md
(SSE + changes cursor); device session shipped against
140fa9c (GET /me, X-Directo-Account, GET /devices/locations,
POST /devices/heartbeat — /me gap closed). Unauth probes
2026-12-30: all four routes 401 in ~0.5s on Render.
Remaining backend-side: authenticated acceptance with
sandbox credentials (owner multi-account switch, staff
single-location isolation, revoked candidate 403, heartbeat
coalescing) and the TABLET_STREAM checks with two owner
sessions on a real tablet (screen-off, duplicate alert).
Membership display names would help the account selector:
today candidates are ids only, shown as "Compte ••••1234"
unless the backend sends a name/label (tablet parses it).

Tablet redesign is complete against existing contracts. These
need DirectoBack work; tablet degrades honestly until then
(no fake success, no invented data):

1. Owner-scoped pause: `POST /brands/:id/pause`,
   `POST /stores/:storeId/status` (tenant-scoped, verified
   provider sync returned). OpenAPI Store has no
   externalStoreId, so verified Uber pause cannot fire from
   the owner tablet today.
2. `GET /refunds` + `POST /orders/:id/dispute` (404 in sandbox;
   Remboursements tab is demo/empty in live until then).
   Deliveroo real-time vs Uber reporting-CSV delay must be
   labelled in payload (`source`, `settledAt`).
3. Courier fields on orders: `courierName`, `courierEtaMinutes`
   / `courierArrivesAt`, normalized `courierStatus` enum
   (tablet translates to French; raw SCHEDULED never shown).
4. Scheduled-order field name confirmation
   (`scheduledFor` assumed; tablet parses aliases defensively).
5. Menu disable durations 30min/1h (today: Uber until next
   05:00 Europe/Paris, Deliveroo until reopening). Tablet sheet
   says so; add `durationMinutes` to PATCH availability.
6. Prep-time: accept with realistic prep (tablet now sends
   staff-chosen chips) + early-ready update-ready-time=now so
   the Uber client app does not anchor on a 15-min promise.
7. Payouts: `GET /payouts` confirmed amounts (Récap currently
   estimates Uber 30% / Deliveroo 25%, labelled estimé).
8. Uber `pos_data` exposure (manualAcceptance / order manager)
   for cutover verification from DirectoBack.
9. Direct-order ingestion from Directo.io as canonical order
    provider `direct` so direct orders ring the tablet.
10. Store hours + prep-time persistence per brand/store.
11. Review-request endpoint `POST /orders/:id/review-request`.

No production configuration was changed by the tablet work.
