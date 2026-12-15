# docs/INTEGRATION.md — Directo Backend Integration Contract

This document lists every abstract repository interface (`// INTEGRATION POINT`), its methods/signatures, the domain models, and their JSON shapes. The real backend lives at `~/Desktop/DirectoBack` (`docs/CONTRACT.md`). The Flutter app uses **no network** — all repository methods are backed by mock implementations with simulated 200–600ms latency injected via Riverpod DI.

## 1. Dependency Injection

File: `lib/core/di/di_container.dart`

Providers (all mock implementations, marked `// INTEGRATION POINT`):

| Provider | Mock Implementation |
|---|---|
| `authRepositoryProvider` | `MockAuthRepository` |
| `orderRepositoryProvider` | `MockOrderRepository` |
| `brandRepositoryProvider` | `MockBrandRepository` |
| `menuRepositoryProvider` | `MockMenuRepository` |
| `printerRepositoryProvider` | `MockPrinterRepository` |

Each mock simulates 200–600ms latency via `Future.delayed` before returning data.

### 1.1 How screens read data

Screens never import `lib/data/mock/`. They watch the providers in `lib/core/di/app_providers.dart` (`currentUserProvider`, `ordersProvider`, `brandsProvider`, `printersProvider`, `menuProvider(brandId)`, `historyProvider`), which only call the repository interfaces. Actions (accept, reject, mark ready, pause, auto-accept, availability, print, login/logout) go through `ref.read(xRepositoryProvider)`.

So the real backend plugs in by replacing the `Mock…Repository` classes in `di_container.dart`. Two things the real implementations must do for the UI to stay live:

- `watchOrders`, `watchBrands`, `watchMenu`, `watchPrinters` and `watchUser` must **emit the current value first, then every change** (the mocks show the pattern).
- `AuthRepository.isAuthenticated` must reflect the signed-in state: the router redirects on every `watchUser()` event.

Remaining exceptions: the login screen pre-fills the demo credentials, and the location list on the brands screen comes from `MockData.locations` (there is no location repository yet). The method lists in section 2 predate the current interfaces; `lib/domain/repositories/` is the source of truth.

## 2. Repository Interfaces

### 2.1 AuthRepository

File: `lib/domain/repositories/auth_repository.dart`

```dart
abstract class AuthRepository {
  // INTEGRATION POINT
  bool get isAuthenticated;
  Stream<User?> watchUser();
  Future<User> login(String email, String password);
  Future<void> logout();
  Stream<bool> watchIsOnline();
}
```

**Mock:** `MockAuthRepository` in `lib/data/mock/mock_auth_repository.dart`
- Hardcoded user: `gerant@panuozzo.fr / Directo2026!`
- `isAuthenticated` always `true` (mock)

### 2.2 OrderRepository

File: `lib/domain/repositories/order_repository.dart`

```dart
abstract class OrderRepository {
  // INTEGRATION POINT
  Stream<List<Order>> watchOrders({String? brandId, String? channelId, OrderStatus? status});
  Future<Order> getOrder(String orderId);
  Future<void> updateOrderStatus(String orderId, OrderStatus status);
  Future<void> acceptOrder(String orderId, {int? prepTimeMinutes});
  Future<void> rejectOrder(String orderId, String reason);
}
```

**Mock:** `MockOrderRepository` in `lib/data/mock/mock_order_repository.dart`
- Watches `MockData.mockOrders`
- Simulated accept/reject transitions order status

### 2.3 BrandRepository

File: `lib/domain/repositories/brand_repository.dart`

```dart
abstract class BrandRepository {
  // INTEGRATION POINT
  Stream<List<Brand>> watchBrands({String? locationId});
  Future<Brand> getBrand(String brandId);
  Future<void> pauseBrand(String brandId, Duration duration);
  Future<void> resumeBrand(String brandId);
  Future<void> pauseChannel(String brandId, String channelId);
  Future<void> resumeChannel(String brandId, String channelId);
}
```

**Mock:** `MockBrandRepository` in `lib/data/mock/mock_brand_repository.dart`

### 2.4 MenuRepository

File: `lib/domain/repositories/menu_repository.dart`

```dart
abstract class MenuRepository {
  // INTEGRATION POINT
  Future<Menu> getMenu(String brandId);
  Future<void> setItemAvailable(String brandId, String categoryId, String itemId, bool available);
  Future<void> saveMenu(String brandId, Menu menu);
}
```

**Mock:** `MockMenuRepository` in `lib/data/mock/mock_menu_repository.dart`

### 2.5 PrinterRepository

File: `lib/domain/repositories/printer_repository.dart`

```dart
abstract class PrinterRepository {
  // INTEGRATION POINT
  Stream<List<Printer>> watchPrinters();
  Future<Printer> getPrinter(String printerId);
  Future<void> assignPrinter(String brandId, String station, String printerId);
  Future<void> printTicket(Order order, Printer printer, {int copies = 1});
  Future<void> testPrint(Printer printer);
  Stream<PrinterStatus> watchPrinterStatus(String printerId);
}
```

**Mock:** `MockPrinterRepository` in `lib/data/mock/mock_printer_repository.dart`

## 3. Domain Models & JSON Shapes

All models are immutable `Equatable` classes with `fromJson`/`toJson` in `lib/domain/models/`.

### 3.1 User

```dart
class User {
  final String id;
  final String email;
  final String name;
  final UserRole role; // gerant, caissier, cuisine
}
```

JSON:
```json
{
  "id": "usr_1",
  "email": "gerant@panuozzo.fr",
  "name": "Gérant Panuozzo",
  "role": "gerant"
}
```

### 3.2 Brand

```dart
class Brand {
  final String id;
  final String name;
  final String locationId;
  final bool isPaused;
  final bool autoAcceptEnabled;
  final List<Channel> channels;
}

class Channel {
  final String id;
  final String name; // 'Directo site', 'Uber Eats', 'Deliveroo'
  final bool isPaused;
  final bool autoAcceptEnabled;
}

enum SyncStatus { synced, pending, error }

class OpeningSlot {
  final bool isOpen;
  final String openTime;   // '11:00'
  final String closeTime;  // '00:00'
}
```

JSON (Brand):
```json
{
  "id": "brand_woodi",
  "name": "Woodi Pizza",
  "locationId": "loc_1",
  "isPaused": false,
  "autoAcceptEnabled": false,
  "channels": [
    {"id": "ch_directo", "name": "Directo site", "isPaused": false, "autoAcceptEnabled": true},
    {"id": "ch_uber", "name": "Uber Eats", "isPaused": false, "autoAcceptEnabled": false},
    {"id": "ch_deliveroo", "name": "Deliveroo", "isPaused": false, "autoAcceptEnabled": false}
  ],
  "openingHours": {"0": {"isOpen": true, "openTime": "11:00", "closeTime": "00:00"}}
}
```

### 3.3 Order

Fields aligned with `docs/CONTRACT.md` (canonical order):

```dart
class Order {
  final String id;            // 'uber_...' / 'deliveroo_...' deterministic
  final String restaurantId;  // 'rest_panuozzo'
  final String brandId;
  final String brandName;
  final String channelId;
  final String channelName;
  final OrderSource source;   // directo, uberEats, deliveroo
  final OrderStatus status;   // nouvelle, preparation, prete, terminee, rejetee
  final List<OrderItem> items;
  final double total;         // euros (dashboard field)
  final int totalCents;       // canonical integer cents
  final OrderType type;       // livraison, emporter
  final DateTime createdAt;
  final String? customerName;
  final String? customerPhone;
  final String? courierName;
  final int? courierEtaMinutes;
  final bool late;
  final bool printed;
  final String? rejectedReason;
  final bool autoAccepted;
}
```

JSON:
```json
{
  "id": "uber_12345",
  "restaurantId": "rest_panuozzo",
  "brandId": "brand_woodi",
  "brandName": "Woodi Pizza",
  "channelId": "ch_uber",
  "channelName": "Uber Eats",
  "source": "uberEats",
  "status": "nouvelle",
  "items": [
    {"name": "Margherita", "qty": 2, "price": 12.50, "modifiers": [], "notes": null}
  ],
  "total": 27.50,
  "totalCents": 2750,
  "type": "livraison",
  "createdAt": "2026-12-09T12:04:00Z",
  "customerName": "Thomas L.",
  "customerPhone": "+33 6 00 00 00 01",
  "courierName": "Uber coursier",
  "courierEtaMinutes": 12,
  "late": false,
  "printed": true,
  "rejectedReason": null,
  "autoAccepted": false
}
```

### 3.4 OrderItem / OrderItemModifier

```json
{
  "name": "Margherita",
  "qty": 2,
  "price": 12.50,
  "modifiers": [
    {"name": "Extra cheese", "qty": 1, "price": 2.00}
  ],
  "notes": "Sans oignon"
}
```

### 3.5 Menu

```dart
class Menu {
  final String id;
  final String brandId;
  final String brandName;
  final List<MenuCategory> categories;
  final DateTime updatedAt;
}

class MenuCategory {
  final String id;
  final String name;
  final List<MenuItem> items;
}

class MenuItem {
  final String id;
  final String name;
  final String? description;
  final double price;
  final bool available;
  final String? photoUrl;
  final List<ChannelPrice> channelPrices;
}

class ChannelPrice {
  final String channelId;
  final double price;
  final bool visible;
}

class MenuOptionGroup { ... }  // id, name, required, options[]
class MenuOption { ... }       // id, name, price
```

JSON (Menu):
```json
{
  "id": "menu_woodi",
  "brandId": "brand_woodi",
  "brandName": "Woodi Pizza",
  "updatedAt": "2026-12-08T10:00:00Z",
  "categories": [
    {
      "id": "cat_pizzas",
      "name": "Pizzas",
      "items": [
        {
          "id": "item_1",
          "name": "Margherita",
          "description": "Tomate, mozzarella, basilic",
          "price": 12.50,
          "available": true,
          "photoUrl": null,
          "channelPrices": [
            {"channelId": "ch_directo", "price": 12.50, "visible": true},
            {"channelId": "ch_uber", "price": 14.50, "visible": true},
            {"channelId": "ch_deliveroo", "price": 14.50, "visible": true}
          ],
          "optionGroups": [
            {"id": "og_taille", "name": "Taille", "required": true, "options": [
              {"id": "opt_m", "name": "Moyenne", "price": 0},
              {"id": "opt_g", "name": "Grande", "price": 2.0}
            ]}
          ]
        }
      ]
    }
  ]
}
```

### 3.6 Printer

```dart
class Printer {
  final String id;
  final String name;
  final String brandId;
  final PrinterStation station; // cuisine, bar, caisse
  final PrinterStatus status;   // online, offline, error
}

enum PrinterStation { cuisine, bar, caisse }
enum PrinterStatus { online, offline, error }
```

JSON:
```json
{
  "id": "printer_cuisine_woodi",
  "name": "Cuisine Woodi",
  "brandId": "brand_woodi",
  "station": "cuisine",
  "status": "online"
}
```

## 4. Provider-to-Canonical Mappings (per docs/CONTRACT.md)

| Uber Field | Canonical | Deliveroo Field | Canonical |
|---|---|---|---|
| `meta.resource_id` | `externalOrderId` | `body.order.id` | `externalOrderId` |
| `meta.user_id` | `externalStoreId` | `location_id\|brand_id` | `externalStoreId` |
| — | `totalCents` | `total_price.fractional` | `totalCents` |
| — | `total` | `total_price.fractional / 100` | `total` |
| Accept: `prepare_time_in_seconds` | `prepTimeMinutes` | — | — |
| Deny: `reason.code` | `rejectReason` | — | — |

Deterministic order ID: `uber_{externalOrderId}` or `deliveroo_{sanitised_externalOrderId}`.

## 5. Money Handling

- Canonical source of truth: integer cents (`totalCents`, `item.priceCents`).
- Dashboard field: euros (`total`, `item.price`) = `cents / 100`.
- Do not assert item totals sum to order total (order-level total is authoritative).
