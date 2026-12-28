/// Firebase email/password login — the only live auth path.
/// Plain white, RusHour-simple, big touch targets for kitchen
/// staff. Demo mode bypass stays one tap away.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/auth_service.dart';
import '../../data/providers.dart';
import '../widgets/directo_logo.dart';

class LoginScreen extends ConsumerStatefulWidget {
  LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _passwordVisible = false;
  bool _busy = false;
  String? _error;
  bool _prefilled = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Entrez votre e-mail et votre mot de passe.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).signIn(email, password);
      // Persistent login: Firebase session survives restarts;
      // remember e-mail for prefill. Explicit logout only clears.
      ref.read(settingsProvider.notifier).setRememberedEmail(email);
      // Auth gate rebuilds to the app shell on auth-state change.
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Connexion échouée. Réessayez.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _demoBypass() async {
    await ref.read(settingsProvider.notifier).save(demoMode: true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_prefilled) {
      _prefilled = true;
      final remembered = ref.read(settingsProvider).rememberedEmail;
      if (remembered.isNotEmpty) _emailController.text = remembered;
    }
    final auth = ref.watch(authServiceProvider);
    final firebaseReady = ref.watch(firebaseReadyProvider);
    return Scaffold(
      backgroundColor: DirectoColors.bg,
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 480),
            child: Container(padding: EdgeInsets.all(36), decoration: BoxDecoration(color: DirectoColors.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: DirectoColors.border)), child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(child: DirectoLogo(height: 54)),
                SizedBox(height: 20),
                Text(
                  'Connexion',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: DirectoColors.ink,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Connectez-vous avec le compte de votre restaurant '
                  'pour recevoir les commandes en direct.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15.5,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: DirectoColors.secondary,
                  ),
                ),
                SizedBox(height: 28),
                if (!auth.isConfigured &&
                    firebaseReady.valueOrNull == false) ...<Widget>[
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: DirectoColors.warnBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.warning_amber_outlined,
                            color: DirectoColors.warnText),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Connexion indisponible sur cette tablette pour le moment. Le mode démo reste disponible.',
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.4,
                              fontWeight: FontWeight.w700,
                              color: DirectoColors.warnText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 20),
                ],
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: [AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: 'E-mail du restaurant',
                    hintText: 'restaurant@exemple.fr',
                    prefixIcon:
                        Icon(Icons.mail_outline, color: DirectoColors.faint),
                  ),
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w600,
                    color: DirectoColors.ink,
                  ),
                ),
                SizedBox(height: 16),
                TextField(
                  controller: _passwordController,
                  obscureText: !_passwordVisible,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: [AutofillHints.password],
                  onSubmitted: (_) => _busy ? null : _signIn(),
                  decoration: InputDecoration(
                    labelText: 'Mot de passe',
                    prefixIcon: Icon(Icons.lock_outline,
                        color: DirectoColors.faint),
                    suffixIcon: IconButton(
                      tooltip: _passwordVisible ? 'Masquer' : 'Afficher',
                      onPressed: () =>
                          setState(() => _passwordVisible = !_passwordVisible),
                      icon: Icon(
                        _passwordVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: DirectoColors.secondary,
                      ),
                    ),
                  ),
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w600,
                    color: DirectoColors.ink,
                  ),
                ),
                if (_error != null) ...<Widget>[
                  SizedBox(height: 16),
                  Container(
                    padding: EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: DirectoColors.etaRedBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.error_outline,
                            color: DirectoColors.red),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: DirectoColors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Align(alignment: Alignment.centerRight, child: TextButton(
                  onPressed: _busy ? null : () async {
                    final email = _emailController.text.trim();
                    if (email.isEmpty) { setState(() => _error = 'Entrez votre e-mail pour réinitialiser le mot de passe.'); return; }
                    try { await ref.read(authServiceProvider).sendPasswordReset(email);
                      if (mounted) setState(() => _error = 'E-mail de réinitialisation envoyé à $email.');
                    } on AuthException catch (e) { if (mounted) setState(() => _error = e.message); }
                  }, child: Text('Mot de passe oublié ?'))),
                SizedBox(height: 8),
                SizedBox(
                  height: 60,
                  child: FilledButton(
                    onPressed: (_busy || !auth.isConfigured) ? null : _signIn,
                    style: FilledButton.styleFrom(
                      backgroundColor: DirectoColors.terracotta,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: _busy
                        ? SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Colors.white,
                            ),
                          )
                        : Text('Se connecter'),
                  ),
                ),
                SizedBox(height: 14),
                SizedBox(
                  height: 56,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _demoBypass,
                    icon: Icon(Icons.science_outlined),
                    label: Text('Continuer en mode démo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DirectoColors.ink,
                      side: BorderSide(
                          color: DirectoColors.border, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            )),
          ),
        ),
      ),
    );
  }
}
