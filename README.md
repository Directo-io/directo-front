# Directo — tablet app

Android tablet app for Directo: Uber Eats + Deliveroo orders in one feed,
designed for kitchen staff during a Friday rush. Light plain-white UI,
split view (order feed + detail), filter tabs, auto-accept, prep-time
stepper, per-provider open/pause, menu availability, history. French UI.

Design preview (clickable HTML): `preview/directo-tablet-preview-v2.html`.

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

In the app: Réglages → set the DirectoBack base URL and paste a Firebase
ID token, turn off Mode démo, save. Orders poll every 5s with backoff;
actions are optimistic with an offline retry queue.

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

Token is pasted manually until a login flow exists. Release build uses
debug signing — set up a keystore before distributing.
