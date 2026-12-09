# docs/KNOWN_GAPS.md — Directo UX Validation Build

This build is for **UX validation only**. The following are intentional stubs / known gaps:

## Backend & Data
- **No real backend.** All data is in-memory mock (`lib/data/mock/mock_data.dart`). No server, no Firebase, no http/dio anywhere — per project constraint.
- **Simulated latency** (200–600ms) only; no offline sync/queue. The "offline" toggle on the Orders screen just shows the offline UI state.
- **Mock auth** accepts only `gerant@panuozzo.fr` / `Directo2026!` and never expires; no Firebase Auth, no token refresh.
- **State changes are not persisted** — order status changes, pauses, auto-accept toggles, menu edits reset on app restart (and some are visual-only until wired to repositories).

## Provider Integrations
- **Uber Eats / Deliveroo**: no webhooks, no OAuth `client_credentials` flow, no signature verification. Channel data is static mock. Auto-accept toggles per channel are visual only.
- **Accept/reject actions** call the mock repository; no real `POST /orders/{orderId}/accept|reject` calls.
- **Reconciliation job** (15-min drift check per CONTRACT.md) not implemented.

## Menu Upload
- **File picker** works but no real Excel/CSV parsing or channel catalogue upload (Deliveroo Catalogue API). Extracted-menu preview is mock data.

## Printing
- **No real ESC/POS printing.** `PrinterRepository.printTicket` is a mock; ticket preview is rendered in-app only. Printer status changes are simulated.

## UX / Platform
- **Dev panel** behind long-press on the logo is a placeholder (`onLongPress: () {}` in app_shell.dart).
- **Web-first development**: tested on Chrome at tablet viewport (1280×800). Android APK target is configured but not yet built/verified on a device.
- **Sounds**: `assets/sounds/alert.wav` is a generated beep; real alert sound TBD.
- **L10n**: fr is default, en strings exist but no runtime locale switcher in Settings.
- **Some buttons are visual-only** (e.g., pause/resume all, schedule toggles, edit item) pending repository wiring.
