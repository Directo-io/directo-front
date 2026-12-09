import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.hint, this.icon});
  final String title;
  final String hint;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null)
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppTokens.surfaceElevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusFull),
                border: Border.all(color: AppTokens.onSurfaceDisabled, width: 1),
              ),
              child: Icon(icon, size: 44, color: AppTokens.onSurfaceLow),
            ),
          const SizedBox(height: 24),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppTokens.textH2, color: AppTokens.onSurfaceHigh, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppTokens.textBodySmall, color: AppTokens.onSurfaceMid),
          ),
        ],
      ),
    );
  }
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(
            message ?? s.loading,
            style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall),
          ),
        ],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: AppTokens.brandRed),
          const SizedBox(height: 16),
          Text(
            s.error,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppTokens.textH3, color: AppTokens.onSurfaceHigh, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            error,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall),
          ),
          const SizedBox(height: 18),
          OutlinedButton(onPressed: onRetry, child: Text(s.retry)),
        ],
      ),
    );
  }
}

class OfflineState extends StatelessWidget {
  const OfflineState({super.key, required this.onToggle, required this.isOnline});
  final VoidCallback onToggle;
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final text = isOnline ? s.online : s.offline;
    return Container(
      width: double.infinity,
      color: AppTokens.brandAmber.withValues(alpha: 0.14),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.cloud_off, size: 16, color: AppTokens.brandAmber),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '${s.offlineHint}\n$text',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTokens.brandAmber, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onToggle, child: Text(isOnline ? s.goOffline : s.goOnline)),
        ],
      ),
    );
  }
}
