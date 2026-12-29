# Backend gaps for Astra (tablet 2.2.0, 2026-12-29)

Real-time sync client shipped against TABLET_STREAM.md
(SSE + changes cursor). Remaining backend-side: deploy the
stream routes to Render (sandbox was 503 on 2026-12-29
evening; tablet falls back to legacy list on 404 and shows
offline on 503), verify Firestore orders index ready, and
run the TABLET_STREAM acceptance checks with two owner
sessions on a real tablet (screen-off, duplicate alert).

Tablet redesign is complete against existing contracts. These
need DirectoBack work; tablet degrades honestly until then
(no fake success, no invented data):

1. Owner-scoped pause: `POST /brands/:id/pause`,
   `POST /stores/:storeId/status` (tenant-scoped, verified
   provider sync returned). OpenAPI Store has no
   externalStoreId, so verified Uber pause cannot fire from
   the owner tablet today.
2. `GET /me` (account, locations, brands, role) for header
   location selector + Utilisateurs et permissions.
3. `GET /refunds` + `POST /orders/:id/dispute` (404 in sandbox;
   Remboursements tab is demo/empty in live until then).
   Deliveroo real-time vs Uber reporting-CSV delay must be
   labelled in payload (`source`, `settledAt`).
4. Courier fields on orders: `courierName`, `courierEtaMinutes`
   / `courierArrivesAt`, normalized `courierStatus` enum
   (tablet translates to French; raw SCHEDULED never shown).
5. Scheduled-order field name confirmation
   (`scheduledFor` assumed; tablet parses aliases defensively).
6. Menu disable durations 30min/1h (today: Uber until next
   05:00 Europe/Paris, Deliveroo until reopening). Tablet sheet
   says so; add `durationMinutes` to PATCH availability.
7. Prep-time: accept with realistic prep (tablet now sends
   staff-chosen chips) + early-ready update-ready-time=now so
   the Uber client app does not anchor on a 15-min promise.
8. Payouts: `GET /payouts` confirmed amounts (Récap currently
   estimates Uber 30% / Deliveroo 25%, labelled estimé).
9. Uber `pos_data` exposure (manualAcceptance / order manager)
   for cutover verification from DirectoBack.
10. Direct-order ingestion from Directo.io as canonical order
    provider `direct` so direct orders ring the tablet.
11. Store hours + prep-time persistence per brand/store.
12. Review-request endpoint `POST /orders/:id/review-request`.

No production configuration was changed by the tablet work.
