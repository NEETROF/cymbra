// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// Whose account opens Cymbra.
enum SignInProvider { google, apple, email }

/// "Continue with …", in the colours the provider asks for.
///
/// Drawings: `Refonte-connexion-texte-*`, `Refonte-invitation-*`.
class ProviderButton extends StatelessWidget {
  const ProviderButton({
    super.key,
    required this.provider,
    required this.label,
    required this.onPressed,
  });

  final SignInProvider provider;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final dark = tokens.brightness == Brightness.dark;
    const white = Color(0xFFFFFFFF);
    const black = Color(0xFF000000);
    // Google and Apple set these colours for their own buttons.
    final (background, foreground, Color? outline) = switch (provider) {
      SignInProvider.google => (
        white,
        const Color(0xFF1F1F1F),
        dark ? null : const Color(0xFF747775),
      ),
      SignInProvider.apple => (
        dark ? white : black,
        dark ? black : white,
        null,
      ),
      SignInProvider.email => (tokens.surface, tokens.text, tokens.mutedText),
    };
    return FilledButton.icon(
      onPressed: onPressed,
      style:
          cymbraButtonStyle(
            tokens,
            context.metrics,
            size: ButtonSize.form,
            background: background,
            foreground: foreground,
          ).copyWith(
            minimumSize: WidgetStatePropertyAll(Size(0, compact ? 46 : 58)),
            textStyle: WidgetStatePropertyAll(
              context.type.text(
                compact ? TextSize.s16 : TextSize.s18,
                weight: FontWeight.w700,
              ),
            ),
            side: outline == null
                ? null
                : WidgetStatePropertyAll(BorderSide(color: outline)),
          ),
      icon: switch (provider) {
        SignInProvider.google => CustomPaint(
          size: Size.square(compact ? 20 : 24),
          painter: const _GoogleMark(),
        ),
        SignInProvider.apple => Icon(Icons.apple, size: compact ? 22 : 26),
        SignInProvider.email => Icon(
          Icons.mail_outline,
          size: compact ? 20 : 24,
        ),
      },
      label: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// Google's four-colour G, drawn on its own 48 by 48 grid.
class _GoogleMark extends CustomPainter {
  const _GoogleMark();

  @override
  void paint(Canvas canvas, Size size) {
    void part(int color, Path path) =>
        canvas.drawPath(path, Paint()..color = Color(color));
    canvas
      ..save()
      ..scale(size.width / 48, size.height / 48);
    part(
      0xFFEA4335,
      Path()
        ..moveTo(24, 9.5)
        ..relativeCubicTo(3.54, 0, 6.71, 1.22, 9.21, 3.6)
        ..relativeLineTo(6.85, -6.85)
        ..cubicTo(35.9, 2.38, 30.47, 0, 24, 0)
        ..cubicTo(14.62, 0, 6.51, 5.38, 2.56, 13.22)
        ..relativeLineTo(7.98, 6.19)
        ..cubicTo(12.43, 13.72, 17.74, 9.5, 24, 9.5)
        ..close(),
    );
    part(
      0xFF4285F4,
      Path()
        ..moveTo(46.98, 24.55)
        ..relativeCubicTo(0, -1.57, -.15, -3.09, -.38, -4.55)
        ..lineTo(24, 20)
        ..relativeLineTo(0, 9.02)
        ..relativeLineTo(12.94, 0)
        ..relativeCubicTo(-.58, 2.96, -2.26, 5.48, -4.78, 7.18)
        ..relativeLineTo(7.73, 6)
        ..relativeCubicTo(4.51, -4.18, 7.09, -10.36, 7.09, -17.65)
        ..close(),
    );
    part(
      0xFFFBBC05,
      Path()
        ..moveTo(10.53, 28.59)
        ..relativeCubicTo(-.48, -1.45, -.76, -2.99, -.76, -4.59)
        ..relativeCubicTo(0, -1.6, .27, -3.14, .76, -4.59)
        ..relativeLineTo(-7.98, -6.19)
        ..cubicTo(.92, 16.46, 0, 20.12, 0, 24)
        ..relativeCubicTo(0, 3.88, .92, 7.54, 2.56, 10.78)
        ..relativeLineTo(7.97, -6.19)
        ..close(),
    );
    part(
      0xFF34A853,
      Path()
        ..moveTo(24, 48)
        ..relativeCubicTo(6.48, 0, 11.93, -2.13, 15.89, -5.81)
        ..relativeLineTo(-7.73, -6)
        ..relativeCubicTo(-2.15, 1.45, -4.92, 2.3, -8.16, 2.3)
        ..relativeCubicTo(-6.26, 0, -11.57, -4.22, -13.47, -9.91)
        ..relativeLineTo(-7.98, 6.19)
        ..cubicTo(6.51, 42.62, 14.62, 48, 24, 48)
        ..close(),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GoogleMark old) => false;
}
