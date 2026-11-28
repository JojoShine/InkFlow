import 'package:flutter/material.dart';
import '../core/typography.dart';
import '../features/appearance/theme_presets.dart';

/// Lightweight literary monogram mark for InkFlow's toolbar.
class InkBrandMark extends StatelessWidget {
  const InkBrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    return Tooltip(
      message: 'InkFlow',
      child: SizedBox(
        width: 32,
        height: 24,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              'If',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: const [
                  'New York',
                  inkFontFamily,
                  ...inkFontFallback,
                ],
                fontSize: 16,
                fontWeight: FontWeight.w600,
                fontStyle: FontStyle.italic,
                letterSpacing: 0.4,
                height: 1,
                color: colors.accent,
              ),
            ),
            Positioned(
              right: 2,
              bottom: 5,
              child: Container(
                width: 3.2,
                height: 3.2,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: .82),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
