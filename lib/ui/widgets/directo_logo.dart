import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Directo Mono logo pack (03 / Mono): ember mark + wordmark.
/// Light variant (charcoal wordmark) on pale surfaces, dark
/// variant (white wordmark) on dark surfaces, per Guide.txt.
class DirectoLogo extends StatelessWidget {
  DirectoLogo({super.key, this.height = 34});
  final double height;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SvgPicture.asset(
      dark
          ? 'assets/branding/directo-logo-dark.svg'
          : 'assets/branding/directo-logo-light.svg',
      height: height,
      semanticsLabel: 'Directo',
    );
  }
}
