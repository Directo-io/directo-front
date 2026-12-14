import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/core/di/di_container.dart';
import 'package:directo/data/mock/mock_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LoginView extends ConsumerStatefulWidget {
  const LoginView({super.key});

  @override
  ConsumerState<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends ConsumerState<LoginView> {
  final _emailCtrl = TextEditingController(text: MockData.mockUser.email);
  final _passwordCtrl = TextEditingController(text: MockData.mockPassword);
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(AppStrings s) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // The router redirects to /orders as soon as the user is signed in
      await ref.read(authRepositoryProvider).login(_emailCtrl.text.trim(), _passwordCtrl.text);
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = s.authError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppTokens.bgDark,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              color: AppTokens.surfaceElevated,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radiusLg)),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppTokens.brandOrange,
                            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                          ),
                          child: const Icon(Icons.restaurant, color: AppTokens.inkDark, size: 32),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: Text('Directo', style: Theme.of(context).textTheme.displayLarge),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          s.appTagline,
                          style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall),
                        ),
                      ),
                      const SizedBox(height: 32),
                      TextFormField(
                        controller: _emailCtrl,
                        style: const TextStyle(color: AppTokens.onSurface),
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(labelText: s.email, prefixIcon: const Icon(Icons.mail_outline)),
                        validator: (v) => (v == null || v.trim().isEmpty) ? s.email : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordCtrl,
                        style: const TextStyle(color: AppTokens.onSurface),
                        obscureText: true,
                        decoration: InputDecoration(labelText: s.password, prefixIcon: const Icon(Icons.lock_outline)),
                        validator: (v) => (v == null || v.isEmpty) ? s.password : null,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTokens.errorSurface,
                            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                            border: Border.all(color: AppTokens.brandRed.withValues(alpha: 0.6)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: AppTokens.brandRed, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(_error!, style: const TextStyle(color: AppTokens.brandRed, fontSize: AppTokens.textBodySmall)),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      ElevatedButton(
                        onPressed: _loading ? null : () => _submit(s),
                        child: _loading
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: AppTokens.onSurface))
                            : Text(s.signInButton),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTokens.surfaceBright,
                          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, size: 16, color: AppTokens.onSurfaceMid),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Démo : ${MockData.mockUser.email} / ${MockData.mockPassword}',
                                style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
