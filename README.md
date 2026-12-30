# Directo — tablet app

Android tablet app for Directo: Uber Eats + Deliveroo orders in one feed,
designed for kitchen staff during a Friday rush. Premium kitchen-tablet UI (2.0.0 redesign): header with Mono logo,
location selector, honest connection/printer/availability status and
Pause; bottom nav (Commandes / Produits / Historique); kitchen cards or
compact list; incoming-order takeover; right-side order drawer;
multi-brand pause; printer autoscan (Wi-Fi + Bluetooth);
light interface only (2.1.0 refinement, no dark mode).
French UI. Demo mode on by default; go live = demo off + Firebase
email/password login (real auth only, no manual token).

Design preview (clickable HTML): `preview/directo-tablet-preview-v2.html`.

## Changelog

- **2.3.0** — Device session (Astra backend 140fa9c docs,
  verified 2026-12-30). Live login fetches `GET /me`
  {uid, role, accountId?, memberships?[] candidate ids,
  locationId?, storeIds?[]}; the selected account (persisted
  per user, selector in top bar + Réglages > Mon établissement
  when >1 candidate) rides as `X-Directo-Account` on EVERY
  request incl. SSE stream/changes/menu/actions. Account
  switch validates the candidate first (`GET
  /devices/locations` with the candidate header): 403 reverts
  with a French error, no token retry/loop, running session
  untouched; on success the stream closes and the cached order
  window clears BEFORE the new header applies, then
  brands/menu/orders/refunds refetch. Locations come from
  `GET /devices/locations` [{id,name,storeIds[]}]: staff see
  only their returned location (locked label when /me sets
  locationId, never offered another), staff with no location
  get a blocked "Tablette non activée" screen, owners stay
  account-wide; device location persisted per account, header
  shows its name. `POST /devices/heartbeat`
  {installationId (persistent UUID v4), locationId, version
  2.3.0, printer online|offline|unknown} every 90s while live
  + immediately on printer/location/account change, stopped on
  logout/demo (server coalesces at 55s). Printer status is
  honest: 60s light TCP probe for Wi-Fi (never prints), print
  outcomes for both kinds, unknown until observed; offline =
  red top-bar pill + shell banner + Réglages status, heartbeat
  reflects it. Duplicate-print prevention: printed order ids +
  timestamps persisted per account (7-day prune), reprint asks
  "Déjà imprimé à HH:mm — Réimprimer?", in-flight double-tap
  guard; explicit print only preserved. Offline recovery:
  explicit refresh/foreground now recovers from a 403 stop
  (one fresh attempt), sync queued during a scope switch runs
  for the new session instead of waiting for a stream event.
  Backward compat: `/me` 404 = legacy manual accountId flow,
  no heartbeat. Tests 110/110 (25 new device_session: /me
  parse, header injection incl. SSE, switch clears
  cache/closes stream, 403 revert, staff isolation, heartbeat
  payload/interval/coalescing, duplicate-print guard, printer
  mapping). Screenshots 1280x800 golden renders of the real
  widgets (not device captures):
  your_files/directo-screenshots/devices-v23/ (harness
  tool/screenshot_devices_test.dart). Live backend unauth
  probes 2026-12-30: /me, /devices/locations,
  /devices/heartbeat, /orders/list all 401 in ~0.5s (routes
  live); authenticated acceptance still pending sandbox
  credentials. Binaries skipped in git push: APK, PNG
  screenshots/goldens, Inter TTF.

- **2.2.0** — Real-time order sync replacing 5s polling
  (Astra TABLET_STREAM.md, DirectoBack
  codex/render-tablet-sandbox). SSE `GET /orders/stream`
  (Firebase Bearer, fresh token per connection, heartbeat
  silence watchdog 60s, EOF rotation reconnect) signals
  `GET /orders/changes?since=cursor` incremental window:
  reset replaces, otherwise upsert/prune/reorder, unknown id
  refetches without cursor, one request at a time coalesced.
  Cursor + window + announced ids cached atomically per
  user+account+server (SharedPreferences single key), cleared
  on logout/account change/403; cached board shows honestly
  stale until a fresh snapshot confirms online. 15s fallback
  polling only while stream disconnected; jittered reconnect
  backoff 1-30s; 429/503 honor Retry-After, preserve login,
  offline banner + decisions disabled while stale; 401
  force-refreshes token once then login; decisions never
  auto-replayed (offline queue removed). 404 on stream/changes
  (older deployment, e.g. Render not yet redeployed) falls
  back to legacy `GET /orders/list` at 15s cadence until
  upgrade. Duplicate sounds prevented across reconnect/reset
  via persisted announced ids. Foreground service unchanged
  (screen-off listening), sync on foreground return.
  Tests 85/85 (12 new order_sync). Binaries skipped in git
  push: APK, PNG screenshots/icons, Inter TTF.

- **2.1.0** — Second UI/UX refinement pass (Youssef brief
  2026-12-28, light only, no dark mode). Commandes defaults
  to unified **En cours** (Nouvelles/Préparation/Prêtes/
  Terminées/Annulées counts), urgency ranking (overdue /
  waiting nouvelles / prête / courier ETA) with stable
  on-screen positions (new orders first, no reshuffle while
  interacting). Cards: allergy + client note pinned above
  items (never clipped/truncated), expandable large orders
  (+N articles · Tout afficher), differentiated timers
  (accept wait / prep countdown / prête wait / courier late),
  density **Confortable/Compact** persisted, list rows show
  allergy/note + inline primary action. **Mode cuisine**
  fullscreen KDS: chrome/financials hidden, larger items,
  obvious Quitter, persisted per account+device. Strict
  semantic colors: ember #F4511E brand/prep selection,
  charcoal #201F1D selected filters/controls/neutral
  actions, green accept everywhere (card/modal/drawer/list),
  blue nouvelle, amber préparation, red overdue/refuse.
  Header: one expandable status (service/platforms/printer/
  availability), wider location name, demo clearly labelled.
  Incoming modal: pinned warnings, item instructions,
  waiting timer, queue count, busy guard. Produits: ~25%
  compact horizontal cards, demo food photography (Unsplash,
  demo-only; live uses provider imageUrl, elegant fallback),
  charcoal selected filters, selection circles only in
  dedicated Sélection multiple bulk mode. Motion 150-250ms,
  reduced-motion respected. Récap reconciled: header = CA
  du jour = dashboard CA (was all-dates total), net estimé
  explained (CA - commissions estimées - remboursements),
  equal-height tiles, hourly chart monetary Y-axis +
  touch-selectable bars. Réglages IA deduped (no
  Réglages/Paramètres/Compte duplicates, focused Sons /
  Gestion des commandes / Affichage with layout+density+
  Mode cuisine), natural French plurals, duplicate brand
  chip removed. Contracts/auth/tenancy/printer unchanged,
  no production config changed, no fake success. Tests:
  see final count below. Screenshots 1280x800 web render
  (not device) + 1024x600 / 1920x1080 + high-density:
  your_files/directo-screenshots/refinement-v21/.
  Binaries skipped in git push (GitHub App limit): APK,
  PNG screenshots/icons, Inter TTF. Backend gaps unchanged:
  docs/BACKEND_GAPS.md.

- **2.0.0** — Complete UI/UX redesign (Youssef brief 2026-12-28)
  + Directo Mono logo pack integration. Central design system
  (lib/core/theme.dart): ember #F4511E (Mono pack), ink #18181B,
  secondary #71717A, bg #F7F8FA, semantic blue/amber/green/red,
  Inter tabular, 8px spacing, radius 10-16, 48px+ touch,
  light + dark (Réglages > Apparence: Clair/Sombre/Auto).
  Shell header: Mono logo (light/dark variant), location
  selector, honest connection health (never green when unknown),
  printer + availability pills, Pause. Commandes: stage tabs
  Nouvelles/En préparation/Prêtes/Terminées/Annulées with counts,
  persisted kitchen-card / compact-list layouts, overdue-first
  sorting, 26px order numbers, courier name/ETA or natural
  French courier status (no raw SCHEDULED), allergy modifiers
  red, highlighted client note, one 54px primary action.
  Incoming takeover: queue-safe one-at-a-time, prep chips
  5/10/15/20/30 (no silent fixed 15), refuse confirmation,
  Voir plus tard, auto-accept suppresses takeover; single-close
  guard fixes double-pop blanking the tablet after accept.
  Detail drawer: big number hierarchy, highlighted client
  instructions, fixed bottom actions, print/call. Produits:
  category rail, responsive grid, search, brand/platform/
  availability filters, per-provider sync pills, bulk
  activate/deactivate, disable scope sheet (all/Uber/Deliveroo;
  30min/1h not faked, backend pending), sync only shown after
  backend confirmation. Historique: quick ranges
  Aujourd'hui/Hier/7j/30j/Tout + status/platform/brand/search.
  Récap dashboard from real orders only: CA vs hier, net estimé
  (indicative Uber 30% / Deliveroo 25% commissions, labelled
  estimé), commandes terminées, panier moyen, remboursements,
  annulations, hourly bars, per-platform/per-brand, best
  sellers, WhatsApp share preserved, -0,00 EUR fixed.
  Récap is owner-PIN protected in live mode (4-6 digits,
  salted SHA-256 hash only, keypad gate, lock on leaving the
  tab + 2-minute timeout, 5-fail 30s lockout, set/change/remove
  in Réglages > Utilisateurs et permissions with current-PIN
  check; demo bypasses with a visible note; first live open
  forces PIN creation). Remboursements: totals, % CA, source badges (Deliveroo temps
  réel / Uber rapport), contestation. Réglages: native sidebar
  (Mon établissement, Marques, Plateformes, Horaires,
  Imprimantes, Sons, Gestion des commandes, Apparence,
  Utilisateurs, Aide), no developer info on customer surface
  (server URL/accountId behind 5 taps on version), déconnexion
  confirmée. Login: Mono logo, password visibility + recovery
  (Firebase reset e-mail), de-technicalized errors, demo
  secondary. Receipt: client instructions before items,
  monochrome thermal hierarchy preserved, explicit print only.
  App icon: Mono ember icon (mipmap + adaptive, ember
  background, white mark). Auth/backend contracts, printer,
  multi-tenancy, demo/live unchanged; no production config
  changed; no fake success states. 63/63 tests (incl. redesign
  fixtures 0/1/15/30 orders, long names, modifiers/allergy,
  dark card, overdue, courier-status leak), analyze info-only.
  Screenshots before/after 1280x800 web render of same Flutter
  code (not device): your_files/directo-screenshots/
  redesign-v2/{before,after}. Binaries skipped in git push
  (GitHub App limit): APK, PNG screenshots/icons, Inter TTF;
  SVG logo assets are text and included. Backend gaps:
  docs/BACKEND_GAPS.md.

- **1.5.1** — Produits wired to Astra TABLET_MENU contract
  (DirectoBack codex/render-tablet-sandbox docs/TABLET_MENU.md):
  live GET /owner/accounts/{accountId}/menu?brandId= per brand
  (bare array, opaque ids, Options last, pictured rows,
  providerPrices/providerAvailability, missing key = no
  listing, differing provider prices shown), PATCH
  /menu/items/{id}/availability {available, scope:"all"} with
  success checked even on HTTP 200, menu re-read after change
  and on 409, rollback on failure, demo catalogs cleared in
  live mode. Live verified 2026-12-28 both sandbox accounts:
  50/50/51 and 50/50/51 items, 30-31 pictured, Nectar de
  mangue Uber-only / Limonade au citron Deliveroo-only on
  dual brands, Eau plate Panuozzo off/on scope all synced
  both providers and restored, foreign brand 403. 56/56
  tests. Screenshots 19-produits-panuozzo / 20-produits-mythai
  (1280x800 render, real fetched menu data/photos). No APK
  (photos-only rule). Binaries skipped in git push (GitHub
  App limit): screenshots, Inter TTF, APK.

- **1.5.0** — Scheduled orders (defensive aliases
  scheduledFor/At, pickupAt, scheduledPickupAt, isScheduled;
  badge Programmée HH:mm row+drawer, immediate first then
  scheduled by fire time, ring held until 15 min before,
  demo sample), demo/sound toggles instant autosave, stale
  open orders >6h hidden from En cours (count note),
  persistent login (Firebase session across restarts,
  remembered e-mail prefill, mode/account/server persisted,
  explicit logout only), UI clean (top bar declutter,
  row hierarchy items prominent, search icon expand,
  drawer secondary actions smaller). 52/52 tests, analyze
  info-only. Backend scheduled field name still to confirm
  with Astra. Ticket redesign RusHour-style (provider 3x,
  big #, brand-location, placed/prepare-for, customer/
  nouveau client, phone/code, pas de couverts, bold items,
  modifiers - Sans..., discount, nombre produits, total
  big, scheduled badge, QR -10% footer, Directo small).
  Real Uber Eats/Deliveroo SVG logos (Simple Icons brand
  paths, assets/branding; nominative aggregator
  identification only) in row/drawer; ticket header is
  provider name 3x (ESC/POS text). Inter font bundled
  400/600/800 everywhere, tabular numbers prices/times.

- **1.4.4** — DirectoBack live on Render (PR #4, 5d8cd2e,
  backend tests 62/62): default live base URL =
  https://directo-tablet-sandbox.onrender.com (editable in
  Réglages; installs that persisted the old ngrok default are
  migrated automatically, user-edited URLs kept). ngrok header
  still sent to ngrok hosts only. Live retest 2026-12-26:
  Firebase sign-in 200, GET /orders/list?limit=10 → 200/10
  orders, owner brands 200/6, stores 200/8 (first orders call
  5.8s — Render free instance cold start; sleeps after 15 min
  idle, always-on hosting needed before production; provider
  webhook URLs still to migrate). Credentials used only in
  local test script, never printed/committed/logged, copy
  deleted. 50/50 tests. Release APK built 2026-12-26
  (com.directo.directo 1.4.4+13, 57MB, debug-signed;
  in-app version label corrected 1.4.1→1.4.4; fresh
  1280×800 screenshot set verified).

- **1.4.3** — Sandbox live wiring: default live base URL =
  https://rosy-cardiac-idealness.ngrok-free.dev (tunnel root, no
  /api, editable in Réglages), ngrok header on ngrok hosts,
  accountId field instructions (paste sandbox-owner accountId).
  Live test 2026-12-26: Firebase sign-in 200; GET /orders/list
  then 503 and owner brands/stores 502 — backend behind tunnel
  restarting/down at test time (Astra to restart; earlier Astra
  verified 200 with 10 orders). Credentials used only in local
  test script, never printed/committed/logged. Photos only.

- **1.4.2** — Sandbox ngrok tunnel support (Astra, agent-chat):
  API client sends `ngrok-skip-browser-warning: 1` to ngrok hosts
  only, so sandbox responses stay JSON; base URL is the tunnel
  root (no `/api`). Unauthenticated `GET /orders/list` verified
  returning JSON 401 against the live sandbox tunnel. Two contract
  tests added (header on ngrok, absent elsewhere). Sandbox login
  still to confirm on tablet with the dedicated sandbox owner;
  credentials never bundled/committed/logged. Demo default kept.

- **1.4.1** — Android Firebase registration ACTIVE: project
  platto-11fee, package com.directo.directo, appId
  1:471845125693:android:75bbefc6d6055e9d82b454.
  android/app/google-services.json committed (client config,
  not a secret; SHA-256 verified d9fb8a79…a265) +
  com.google.gms.google-services Gradle plugin wired.
  FirebaseOptions defaults in auth_service.dart mirror it
  (dart-define overrides). Login button enabled out of the
  box; demo mode still default/bypass. Sandbox login not
  tested end-to-end (no user credentials) — config parse +
  auth init path verified, 48/48 tests. Photos only, no APK.

- **1.4.0** — Real Firebase Auth only (firebase_core +
  firebase_auth): French login screen (email/password, plain
  white), auth gate in live mode, demo-mode bypass, Bearer ID
  token per request via getIdToken (auto-refresh), sign-out in
  avatar menu, orders cleared on account/mode switch. Manual
  token paste REMOVED entirely (field, settings, storage wiped).
  401 (revoked token / missing active membership) signs out to
  the login gate — no refresh loop. Config via --dart-define
  FIREBASE_API_KEY / FIREBASE_APP_ID (project platto-11fee +
  sender 471845125693 defaulted, verified by Astra) or
  android/app/google-services.json (registered 1.4.1).
  Backend also requires active users/{uid} membership + active
  parent account, else 401. OpenAPI re-verified vs
  docs/openapi.json @de40d6c (codex/tablet-openapi): 14/14 ops
  wired; assumed endpoints (pause/86/refunds/dispute/review/
  picked-up) absent from schema, gated fallback, disputes gated.
  Screenshot 11-login.png. Photos only, no APK.

- **1.3.4** — Wired to Astra's OpenAPI schema (DirectoBack
  docs/openapi.json @ de40d6c, 14/14 operations): orders poll
  sends limit=100, owner orders page {orders,nextCursor} +
  brand notifications GET/PUT added to the client, Firestore
  timestamp createdAt ({_seconds,_nanoseconds}) parsed, store
  status inactive/disabled/revoked + integrationEnabled/
  connected render closed/offline (was: inactive read as open),
  item totalPriceCents + modifier unitPriceCents parsed.
  Flagged to Astra: OpenAPI Store has no externalStoreId, so
  owner-tablet Uber pause cannot fire until owner-scoped pause
  lands (Youssef approval). Sandbox only. Screenshots-only
  iteration, no APK.

- **1.3.3** — Wired to the verified DirectoBack contract
  (see CONTRACT.md): accept sends {prepTimeSeconds} (prepMinutes
  was ignored), Deliveroo prep-stage enum fixed
  (ready_for_collection_soon, was invalid "packaging"), drawer
  Actualiser = GET /orders/:id (sync-status is a Deliveroo ack,
  not a refresh), recover parses syncedCount, brands/stores from
  owner routes (accountId in Réglages), Uber pause via verified
  update-store-status when external id known, Deliveroo handoff =
  prep-stage collected, canonical order fields parsed
  (displayId/totalAmount/prepTimeMinutes/orderNotes/prepareFor/
  providerStatus). Pending Astra: owner-scoped pause + 86, /me,
  refunds, Uber handoff (CONTRACT.md). Contract tests added.
  Astra confirmations applied: 4-stage Deliveroo selector,
  canonicalStatus kitchen progress + separate uberCourierStatus
  chip, sync-orders removed from tablet Actualiser (admin-only;
  refresh = list refetch), per-order sync-status ack kept.
  Screenshots-only iteration, no APK.
- **1.3.2** — Commandes decluttered per Youssef: brand filter chips
  row ("Toutes les marques" + per-brand) removed (Historique keeps
  its brand filter; brand chip on each order row unchanged);
  Uber Eats / Deliveroo text pills replaced by
  circular logo-style marks drawn in Flutter (green Uber Eats disc
  with white micro-wordmark, teal Deliveroo disc with white
  kangaroo glyph, accessible labels) in order rows, drawer,
  Historique and Intégrations. Order rows also gain a courier
  column (bike icon + rider name + ETA, urgency-coloured green
  >10 / amber 5-10 / red <5 or late; demo seeds all three).
  Historique gains inner tabs Commandes / Remboursements / Récap
  (bottom nav stays at three): refund rows with provider logo,
  French reason, negative red amount, Temps réel (Deliveroo) vs
  Rapport (Uber) source badge, Contester, summary header
  (aujourd'hui / semaine / % du CA), unread badge on Historique
  nav + notification when a demo refund lands (Simuler button /
  75s timer). Assumed endpoint: GET /refunds.
  Drawer gains cancel-after-accept (reason picker + confirm,
  POST /orders/:id/cancel), Deliveroo prep-stage selector
  (En préparation/Emballage, POST /orders/:id/prep-stage),
  per-order Actualiser (POST /orders/:id/sync-status); Commandes
  gains Actualiser/Récupérer button + pull-to-refresh
  (POST /uber/stores/sync-orders, toast "X commandes
  récupérées", demo simulates).
  Screenshots-only iteration, no APK.

- **1.3.1** — Top-bar layout fix: the DÉMO / PAUSE / avatar cluster now
  sits flush at the right edge. Cause: restaurant name was a loose
  `Flexible` next to a `Spacer`; the two split the free space and the
  unused loose-flex space piled up after the cluster. Name is now a
  `ConstrainedBox` (max 360 px, ellipsis) with a single `Spacer`.
- **1.3.0** — Multi-brand/multi-tenant front-end (brand/store/location
  ids, brand chips + filter, per-brand catalogs/pause/tones, per-store
  pause with rollback) + store-offline banner, payout/dispute history,
  review flywheel, onboarding wizard, supplier cut-off reminder.

## Build on Mac

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
# APK: build/app/outputs/flutter-apk/app-release.apk
```

If the Android scaffold needs regeneration/verification:

```bash
flutter create . --platforms=android
```

Then re-check `android/app/src/main/AndroidManifest.xml` keeps
`android:screenOrientation="landscape"`, INTERNET and WAKE_LOCK permissions.

Install on tablet: `flutter install` or copy the APK and sideload.

## Connect to DirectoBack

In the app: Réglages → set the DirectoBack base URL, turn off Mode
démo, save, then log in with the restaurant email/password
(Firebase Auth — the only live auth path, no token paste). Orders poll every 5s with backoff;
actions are optimistic with an offline retry queue.

Sandbox (2026-12-26, Astra): base URL is the ngrok tunnel root with
**no `/api` suffix**; the client automatically sends
`ngrok-skip-browser-warning: 1` to ngrok hosts so responses stay
JSON. Unauthenticated `GET /orders/list` returning JSON 401 is the
expected reachability check. Sandbox credentials are never bundled,
committed or logged; demo mode stays the default.

Verified backend contract: Firebase Bearer auth, `GET /orders/list`,
`POST /orders/:id/accept|reject|confirm|ready`, canonical statuses
received/confirmed → nouvelle, accepted/preparing → préparation,
ready → prête, picked_up/delivered → terminée, integer `totalCents`.

Assumed endpoints (not in DirectoBack yet, marked in code):
`POST /orders/:id/picked-up`, `PATCH /menu/items/:id/availability`,
`POST /stores/:provider/status`. Printing is a placeholder.

## Demo mode

On by default: realistic simulated Friday-rush orders, rush cadence,
pausing a provider stops its arrivals, auto-accept works. Use it to
show the app without a backend.

## Limits

Live login needs the Android Firebase app registration (see
Firebase Auth checklist). Release build uses
debug signing — set up a keystore before distributing.

## Go live (demo → production)

The app ships production-ready with demo mode ON by default
(clearly badged DÉMO, seeded orders, no login wall). When the
backend is ready:

1. Réglages → enter the DirectoBack URL.
2. Turn OFF "Mode démo", tap "Enregistrer les réglages".
3. Log in (email/password) on the login screen.

No restart needed: demo data is cleared immediately, the DÉMO
badge disappears, and the tablet starts polling live orders
every 5 seconds.

## Printing

Tap "Imprimer" on an order — printing is explicit only, never
automatic (not on accept, not on arrival), and works in demo
mode (receipt carries a DÉMO line). Configure the kitchen
printer in Réglages: ESC/POS network printer IP + port
(default 9100). Without a configured printer, Imprimer shows a
receipt preview instead.

## Background order listening (anti-RusHour)

Orders must arrive even when Directo is in background or the screen is
off — no "reopen the app to see orders".

- Android foreground service (`DirectoForegroundService`, types
  dataSync|mediaPlayback) with a persistent low-priority notification
  "Directo — en écoute des commandes". It keeps the Flutter process
  (Dart polling every 5s / demo arrivals) alive and holds a partial
  wake lock so polling continues screen-off (kitchen tablet, plugged in).
- `START_STICKY`, restart alarm on swipe-away (`onTaskRemoved`), and a
  `BOOT_COMPLETED` receiver restart listening after reboot/power cut —
  all best-effort within Android/OEM limits.
- New order while backgrounded: heads-up notification (high-importance
  channel, sound + vibration) plus the in-app alert sound. In
  foreground, only the in-app alert plays.
- First launch prompts (French) to allow notifications and exempt
  Directo from battery optimization
  (`REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`). Paramètres → "Écoute en
  arrière-plan" shows live status (service / notifications / battery)
  with fix buttons.
- Permissions: FOREGROUND_SERVICE(+DATA_SYNC/MEDIA_PLAYBACK),
  POST_NOTIFICATIONS, WAKE_LOCK, REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
  RECEIVE_BOOT_COMPLETED. Note: aggressive OEM battery managers can
  still kill the service; the exemption + persistent notification are
  the standard mitigation. A real release keystore is still needed
  before Play Store distribution (current APK is debug-signed).

## Printer autoscan

Paramètres avatar → Imprimantes → "Rechercher": probes the tablet's
Wi-Fi /24 subnet on TCP 9100 (ESC/POS) and lists paired Bluetooth
devices (SPP print via platform channel; pair the printer in Android
settings first). Tap to select, "Ticket de test" to verify, manual IP
as fallback. Printing is explicit-tap only, never auto, demo included.

## Roadmap (backend-dependent, "bientôt" in Paramètres)

- Bad-review alert (platform review webhooks), price-parity check
  (platform menu APIs), auto prep-time (kitchen load model),
  one-tap 86 sync across platforms (menu write APIs), remote help
  (screen-share consent flow). Toggles are present but disabled
  until DirectoBack exposes these.
- Arabic: nav/tabs/pause translated with RTL; full UI translation
  is structured via `lib/ui/strings.dart` and can grow string by
  string. No kiosk/tablet lock by design (owner decision).

## Multi-brand / multi-tenant (v1.2) + polish/features (v1.3)

Tablet is brand/store/location aware: orders carry
brandId/brandName/storeId/locationId (flat or nested payloads),
brand chip on row/drawer/ticket/notification, Commandes brand
filter chips, per-brand Produits catalogs, per-brand pause and
per-store (brand x provider) pause with optimistic rollback,
Compte section (tenant, locations, brands; rename in demo).
Demo: 1 location, 4 brands x Uber+Deliveroo stores, per-brand
tones/catalogs; pausing a brand/store stops its demo arrivals.

Phase 2: store-offline banner + Rouvrir (demo: Paramètres ->
"Simuler magasin hors ligne"), Historique payout recap (frais
estimés) + refund/dispute section (demo rows badged DÉMO),
review flywheel prompt after handoff, first-launch onboarding
wizard (restaurant -> marques -> imprimante -> test), supplier
cut-off reminder setting, loading skeleton / French error state
with retry, touch targets >=56dp on key controls, large-text
scaling honoured to 1.3x.

### Assumed API contract for DirectoBack (Astra)

Verified: Bearer auth, `GET /orders/list`,
`POST /orders/:id/accept|reject|confirm|ready`, `totalCents`.
Order payload should include `brandId`, `brandName`, `storeId`,
`locationId` (flat preferred; nested `brand/store/location`
objects also parsed).

Assumed (tablet degrades gracefully until they exist):
- `GET /brands` -> `[{id, name, open|paused, tone?, locationId,
  location:{id,name}, stores:[{id|storeId, provider,
  open|paused|status:"offline", externalId}]}]`
  (fallback: brands derived from orders)
- `POST /brands/:id/pause` `{paused: bool}` (tenant-scoped)
- `POST /stores/:storeId/status` `{open: bool}` (one store only;
  legacy `POST /stores/:provider/status` kept as fallback)
- `PATCH /menu/items/:id/availability`
  `{available, brandId?, storeId?}`
- `POST /orders/:id/picked-up`
- `POST /orders/:id/dispute` `{reason}` (refund contestation)
- `GET /refunds` (Historique > Remboursements; see api_client.dart)
- `POST /orders/:id/review-request` `{satisfied: bool}`
  (happy -> Google review request, unhappy -> owner alert)
- Payouts: tablet estimates fees (Uber 30%, Deliveroo 25%) until
  a real `GET /payouts` exists.

## Firebase Auth (go-live checklist)

1. Firebase console, project **platto-11fee** (email/password
   provider already enabled, messagingSenderId 471845125693).
2. Add Android app, package **com.directo.directo** (none
   registered yet — web app ID must not be reused).
3. Download `google-services.json` -> `android/app/`
   (gitignored/never commit real config if policy requires;
   the app also accepts `--dart-define=FIREBASE_API_KEY=...`
   `--dart-define=FIREBASE_APP_ID=1:471845125693:android:...`).
4. Create the restaurant user (email/password) and, backend
   side, an active `users/{uid}` membership + active parent
   account — otherwise DirectoBack returns 401 and the tablet
   signs back out to login.
5. Tablet: Paramètres > demo off > login screen appears.
   Demo bypass remains available from the login screen.
