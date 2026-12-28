import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../data/recap_pin.dart';

/// PIN gate for Récap/analytics. Locks when the tab is left
/// (widget unmounts) and after 2 minutes unlocked. Demo mode
/// bypasses with a visible note (demo data only). If no PIN is
/// set yet in live mode, the owner creates one here first.
class RecapPinGate extends ConsumerStatefulWidget {
  RecapPinGate({super.key, required this.child});
  final Widget child;
  @override ConsumerState<RecapPinGate> createState() => _RecapPinGateState();
}

class _RecapPinGateState extends ConsumerState<RecapPinGate> {
  bool? _hasPin; bool _unlocked = false;
  String _entry = ''; String? _firstEntry; String? _error;
  int _fails = 0; DateTime? _lockedUntil; Timer? _timeout;

  @override void initState() { super.initState(); _load(); }
  @override void dispose() { _timeout?.cancel(); super.dispose(); }
  Future<void> _load() async {
    final has = await RecapPin.hasPin();
    if (mounted) setState(() => _hasPin = has);
  }
  void _unlock() {
    setState(() { _unlocked = true; _entry = ''; _error = null; _fails = 0; });
    _timeout?.cancel();
    _timeout = Timer(Duration(minutes: 2), () {
      if (mounted) setState(() { _unlocked = false; _entry = ''; });
    });
  }
  Future<void> _submit() async {
    if (_hasPin == false) {
      if (_firstEntry == null) {
        setState(() { _firstEntry = _entry; _entry = '';
          _error = 'Confirmez le code'; });
        return;
      }
      if (_firstEntry != _entry) {
        setState(() { _firstEntry = null; _entry = '';
          _error = 'Les codes ne correspondent pas, recommencez'; });
        return;
      }
      await RecapPin.setPin(_entry);
      if (mounted) { setState(() => _hasPin = true); _unlock(); }
      return;
    }
    if (await RecapPin.verify(_entry)) { if (mounted) _unlock(); return; }
    _fails++;
    setState(() { _entry = '';
      _error = _fails >= 5
          ? 'Trop de tentatives, réessayez dans 30 secondes'
          : 'Code incorrect';
      if (_fails >= 5) { _lockedUntil = DateTime.now().add(Duration(seconds: 30)); _fails = 0; }
    });
  }
  void _digit(String d) {
    if (_lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) return;
    if (_entry.length >= 6) return;
    setState(() { _entry += d; if (_error != null && _firstEntry == null) _error = null; });
    if (_entry.length >= 4 && _hasPin == true) {
      // Auto-submit at 4 digits only if that is the PIN length;
      // longer PINs submit via OK. Try verify at 4, else wait.
      RecapPin.verify(_entry).then((ok) { if (ok && mounted) _unlock(); });
    }
  }
  @override Widget build(BuildContext context) {
    final demo = ref.watch(settingsProvider.select((s) => s.demoMode));
    if (demo) return Column(children: [
      Container(width: double.infinity, color: DirectoColors.warnBg,
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Text('Mode démo : récap visible sans code. En service réel, un code propriétaire protège ces chiffres.',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DirectoColors.warnText))),
      Expanded(child: widget.child)]);
    if (_unlocked) return widget.child;
    if (_hasPin == null) return Center(child: CircularProgressIndicator());
    final setup = _hasPin == false;
    Widget key(String label, VoidCallback? onTap, [IconData? icon]) =>
      SizedBox(width: 76, height: 64, child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16))),
        child: icon != null ? Icon(icon, size: 26)
          : Text(label, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: DirectoColors.ink))));
    return Center(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.lock_outline, size: 44, color: DirectoColors.terracotta),
      SizedBox(height: 14),
      Text(setup ? (_firstEntry == null ? 'Créez le code propriétaire' : 'Confirmez le code')
                 : 'Récap protégé',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: DirectoColors.ink)),
      SizedBox(height: 6),
      Text(setup ? '4 à 6 chiffres. Il protège le chiffre d’affaires sur la tablette partagée.'
                 : 'Entrez le code propriétaire pour voir les chiffres.',
        style: TextStyle(fontSize: 14.5, color: DirectoColors.secondary)),
      SizedBox(height: 20),
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 6; i++) Container(width: 14, height: 14,
          margin: EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(shape: BoxShape.circle,
            color: i < _entry.length ? DirectoColors.terracotta : DirectoColors.border))]),
      SizedBox(height: 10),
      SizedBox(height: 22, child: _error == null ? null
        : Text(_error!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DirectoColors.red))),
      SizedBox(height: 8),
      for (final row in [['1','2','3'],['4','5','6'],['7','8','9']])
        Padding(padding: EdgeInsets.only(bottom: 10), child: Row(mainAxisSize: MainAxisSize.min,
          children: [for (final d in row) Padding(padding: EdgeInsets.symmetric(horizontal: 5),
            child: key(d, () => _digit(d)))])),
      Row(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: EdgeInsets.symmetric(horizontal: 5),
          child: key('', _entry.isEmpty ? null
            : () => setState(() => _entry = _entry.substring(0, _entry.length - 1)),
            Icons.backspace_outlined)),
        Padding(padding: EdgeInsets.symmetric(horizontal: 5), child: key('0', () => _digit('0'))),
        Padding(padding: EdgeInsets.symmetric(horizontal: 5),
          child: SizedBox(width: 76, height: 64, child: FilledButton(
            onPressed: _entry.length >= 4 ? _submit : null,
            style: FilledButton.styleFrom(backgroundColor: DirectoColors.terracotta,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            child: Text('OK', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))))),
      ]),
    ])));
  }
}
