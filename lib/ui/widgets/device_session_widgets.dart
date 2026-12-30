import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/device_session.dart';

/// Account selector (GET /me memberships). Only rendered when
/// the user has more than one candidate; switching is validated
/// server-side before it applies (403 = revert + French error).
class AccountSelector extends StatelessWidget {
  AccountSelector({
    super.key,
    required this.candidates,
    required this.selectedAccountId,
    required this.onSelected,
    this.switching = false,
  });

  final List<AccountCandidate> candidates;
  final String selectedAccountId;
  final ValueChanged<String> onSelected;
  final bool switching;

  @override
  Widget build(BuildContext context) {
    if (candidates.length < 2) return SizedBox.shrink();
    AccountCandidate? selected;
    for (final candidate in candidates) {
      if (candidate.accountId == selectedAccountId) selected = candidate;
    }
    return PopupMenuButton<String>(
      tooltip: 'Changer de compte',
      offset: Offset(0, 54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      enabled: !switching,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final candidate in candidates)
          PopupMenuItem<String>(
            value: candidate.accountId,
            child: Row(children: [
              Icon(
                candidate.accountId == selectedAccountId
                    ? Icons.check_circle
                    : Icons.business_outlined,
                size: 20,
                color: candidate.accountId == selectedAccountId
                    ? DirectoColors.green
                    : DirectoColors.secondary,
              ),
              SizedBox(width: 10),
              Text(candidate.label),
            ]),
          ),
      ],
      child: Container(
        height: 48,
        padding: EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: DirectoColors.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (switching)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            )
          else
            Icon(Icons.business_outlined,
                size: 20, color: DirectoColors.secondary),
          SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 180),
            child: Text(
              selected?.label ?? 'Compte',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: DirectoColors.ink,
              ),
            ),
          ),
          Icon(Icons.expand_more, size: 19, color: DirectoColors.faint),
        ]),
      ),
    );
  }
}

/// Device location selector (GET /devices/locations). Staff
/// locked to their /me location see a plain label with a lock —
/// no other location is ever offered. [fallbackLabel] covers
/// demo/legacy (brand-derived location or restaurant name).
class LocationSelector extends StatelessWidget {
  LocationSelector({
    super.key,
    required this.locations,
    required this.selected,
    required this.locked,
    required this.onSelected,
    required this.fallbackLabel,
  });

  final List<DeviceLocation> locations;
  final DeviceLocation? selected;
  final bool locked;
  final ValueChanged<DeviceLocation> onSelected;
  final String fallbackLabel;

  @override
  Widget build(BuildContext context) {
    final label = selected?.name ?? fallbackLabel;
    final child = Container(
      height: 48,
      padding: EdgeInsets.symmetric(horizontal: 14),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.storefront_outlined,
            size: 20, color: DirectoColors.secondary),
        SizedBox(width: 8),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 300),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
              color: DirectoColors.ink,
            ),
          ),
        ),
        SizedBox(width: 4),
        if (locked)
          Icon(Icons.lock_outline, size: 17, color: DirectoColors.faint)
        else if (locations.length > 1)
          Icon(Icons.expand_more, size: 20, color: DirectoColors.faint),
      ]),
    );
    if (locked || locations.length < 2) {
      return Tooltip(
        message: locked
            ? 'Établissement assigné à ce compte'
            : 'Établissement actif',
        child: child,
      );
    }
    return PopupMenuButton<String>(
      tooltip: 'Établissement actif',
      offset: Offset(0, 54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (id) {
        for (final location in locations) {
          if (location.id == id) onSelected(location);
        }
      },
      itemBuilder: (_) => [
        for (final location in locations)
          PopupMenuItem<String>(
            value: location.id,
            child: Row(children: [
              Icon(
                location.id == selected?.id
                    ? Icons.check_circle
                    : Icons.storefront_outlined,
                size: 20,
                color: location.id == selected?.id
                    ? DirectoColors.green
                    : DirectoColors.secondary,
              ),
              SizedBox(width: 10),
              Text(location.name),
            ]),
          ),
      ],
      child: child,
    );
  }
}

/// Compact printer warning pill for the top bar. Hidden when
/// the printer is online or none is configured (the status menu
/// still reports it); red when offline, amber when unverified.
class PrinterStatusPill extends StatelessWidget {
  PrinterStatusPill({
    super.key,
    required this.status,
    required this.hasPrinter,
    this.onTap,
  });

  final PrinterStatus status;
  final bool hasPrinter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (!hasPrinter || status == PrinterStatus.online) {
      return SizedBox.shrink();
    }
    final offline = status == PrinterStatus.offline;
    final color = offline ? DirectoColors.red : DirectoColors.amber;
    return Material(
      color: offline ? Color(0xFFFEE2E2) : Color(0xFFFEF3C7),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 48,
          padding: EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.print_disabled_outlined, size: 20, color: color),
            SizedBox(width: 8),
            Text(
              offline ? 'Imprimante hors ligne' : 'Imprimante non vérifiée',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Full-width printer disconnect banner (shell). Explicit print
/// only is preserved: this warns, it never prints or retries.
class PrinterWarningBanner extends StatelessWidget {
  PrinterWarningBanner({
    super.key,
    required this.printerLabel,
    this.onOpenSettings,
    this.onProbe,
  });

  final String printerLabel;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onProbe;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: DirectoColors.red,
      padding: EdgeInsets.symmetric(horizontal: 22, vertical: 8),
      child: Row(children: [
        Icon(Icons.print_disabled_outlined,
            color: DirectoColors.card, size: 22),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Imprimante hors ligne : $printerLabel — vérifiez '
            'qu\'elle est allumée et sur le même réseau Wi-Fi. '
            'Les tickets ne partiront pas tant qu\'elle est '
            'injoignable.',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: DirectoColors.card,
            ),
          ),
        ),
        if (onProbe != null) ...[
          SizedBox(width: 12),
          SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: onProbe,
              style: OutlinedButton.styleFrom(
                foregroundColor: DirectoColors.card,
                side: BorderSide(color: DirectoColors.card, width: 1.5),
                textStyle: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.w800),
              ),
              child: Text('Revérifier'),
            ),
          ),
        ],
        if (onOpenSettings != null) ...[
          SizedBox(width: 12),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: onOpenSettings,
              style: FilledButton.styleFrom(
                backgroundColor: DirectoColors.card,
                foregroundColor: DirectoColors.red,
                textStyle: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.w800),
              ),
              child: Text('Imprimantes'),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Blocked session (staff without a location, no account, or
/// access refused everywhere): the board is not shown, with a
/// bounded manual retry and logout. Never a retry loop.
class SessionBlockedView extends StatelessWidget {
  SessionBlockedView({
    super.key,
    required this.message,
    required this.onRetry,
    required this.onLogout,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.storefront_outlined,
              size: 64, color: DirectoColors.faint),
          SizedBox(height: 20),
          Text(
            'Tablette non activée',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: DirectoColors.ink,
            ),
          ),
          SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              height: 1.45,
              fontWeight: FontWeight.w600,
              color: DirectoColors.secondary,
            ),
          ),
          SizedBox(height: 28),
          Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 54,
              child: OutlinedButton.icon(
                onPressed: onLogout,
                icon: Icon(Icons.logout, size: 20),
                label: Text('Se déconnecter'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DirectoColors.red,
                  side: BorderSide(color: DirectoColors.border, width: 1.5),
                  padding: EdgeInsets.symmetric(horizontal: 22),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  textStyle: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                ),
              ),
            ),
            SizedBox(width: 14),
            SizedBox(
              height: 54,
              child: FilledButton.icon(
                onPressed: onRetry,
                icon: Icon(Icons.refresh, size: 20),
                label: Text('Réessayer'),
                style: FilledButton.styleFrom(
                  backgroundColor: DirectoColors.charcoal,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(horizontal: 26),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  textStyle: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
