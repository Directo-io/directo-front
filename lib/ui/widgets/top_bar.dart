import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import 'provider_badge.dart';

class TopBar extends ConsumerStatefulWidget {
  const TopBar({super.key});

  @override
  ConsumerState<TopBar> createState() => _TopBarState();
}

class _TopBarState extends ConsumerState<TopBar> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    // Tick every 20s so the minute flips promptly.
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final orders = ref.watch(ordersProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final dateLabel = DateFormat('EEEE d MMMM', 'fr_FR').format(_now);

    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: const BoxDecoration(
        color: DirectoColors.bg,
        border: Border(bottom: BorderSide(color: DirectoColors.border)),
      ),
      child: Row(
        children: <Widget>[
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    settings.restaurantName,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: DirectoColors.ink,
                      height: 1.1,
                    ),
                  ),
                  if (settings.demoMode) ...<Widget>[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: DirectoColors.terracotta,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'DÉMO',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                "Directo · ${orders.todayCount} commandes aujourd'hui",
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
            ],
          ),
          const _Sep(),
          _ProviderToggle(
            provider: Provider.uberEats,
            open: settings.isOpen(Provider.uberEats),
            onTap: () => notifier.setProviderOpen(
              Provider.uberEats,
              !settings.isOpen(Provider.uberEats),
            ),
          ),
          const SizedBox(width: 10),
          _ProviderToggle(
            provider: Provider.deliveroo,
            open: settings.isOpen(Provider.deliveroo),
            onTap: () => notifier.setProviderOpen(
              Provider.deliveroo,
              !settings.isOpen(Provider.deliveroo),
            ),
          ),
          const _Sep(),
          const Text(
            'Acceptation\nautomatique',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: DirectoColors.secondary,
              height: 1.15,
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: settings.autoAccept,
            onChanged: notifier.setAutoAccept,
          ),
          const SizedBox(width: 16),
          const Text(
            'Temps de\npréparation',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: DirectoColors.secondary,
              height: 1.15,
            ),
          ),
          const SizedBox(width: 8),
          _PrepStepper(
            minutes: settings.prepMinutes,
            onChanged: notifier.setPrepMinutes,
          ),
          const Spacer(),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                formatTime(_now),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                dateLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Sep extends StatelessWidget {
  const _Sep();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 40,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      color: DirectoColors.border,
    );
  }
}

class _ProviderToggle extends StatelessWidget {
  const _ProviderToggle({
    required this.provider,
    required this.open,
    required this.onTap,
  });

  final Provider provider;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DirectoColors.panel,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: DirectoColors.border, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ProviderBadge(provider: provider, dimmed: !open),
              const SizedBox(width: 9),
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: open
                      ? const Color(0xFF22A06B)
                      : const Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                open ? 'Ouvert' : 'En pause',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: open
                      ? DirectoColors.green
                      : const Color(0xFFB45309),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrepStepper extends StatelessWidget {
  const _PrepStepper({required this.minutes, required this.onChanged});

  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: DirectoColors.panel,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: DirectoColors.border, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _StepButton(
            icon: Icons.remove,
            onTap: () => onChanged(minutes - 5),
          ),
          SizedBox(
            width: 64,
            child: Text(
              '$minutes min',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: DirectoColors.ink,
              ),
            ),
          ),
          _StepButton(icon: Icons.add, onTap: () => onChanged(minutes + 5)),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 1,
      shadowColor: DirectoColors.shadow,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 19, color: DirectoColors.terracotta),
        ),
      ),
    );
  }
}
