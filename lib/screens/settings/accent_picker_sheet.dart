import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Открывает палитру для выбора произвольного акцентного цвета.
Future<Color?> showAccentPickerSheet({
  required BuildContext context,
  required Color initialColor,
}) {
  return showModalBottomSheet<Color>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => AccentPickerSheet(initialColor: initialColor),
  );
}

class AccentPickerSheet extends StatefulWidget {
  const AccentPickerSheet({super.key, required this.initialColor});

  final Color initialColor;

  @override
  State<AccentPickerSheet> createState() => _AccentPickerSheetState();
}

class _AccentPickerSheetState extends State<AccentPickerSheet> {
  static const double _svHeight = 176;

  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor.withAlpha(0xFF));
  }

  void _setSaturationValue(Offset local, Size size) {
    final saturation = (local.dx / size.width).clamp(0.0, 1.0).toDouble();
    final value = (1 - local.dy / size.height).clamp(0.0, 1.0).toDouble();
    setState(() {
      _hsv = _hsv.withSaturation(saturation).withValue(value);
    });
  }

  void _setHue(double fraction) {
    setState(() {
      _hsv = _hsv.withHue((fraction.clamp(0.0, 1.0) * 359.9).toDouble());
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = _hsv.toColor();
    final palette = AccentPalette.fromColor(color);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [palette.gradientStart, palette.gradientEnd],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: palette.seedColor.withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Свой акцент',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Выберите любой оттенок из палитры',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    palette.hex,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Насыщенность и яркость',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = Size(constraints.maxWidth, _svHeight);
                  final knobX = (_hsv.saturation * size.width - 11)
                      .clamp(0.0, size.width - 22)
                      .toDouble();
                  final knobY = ((1 - _hsv.value) * size.height - 11)
                      .clamp(0.0, size.height - 22)
                      .toDouble();
                  return GestureDetector(
                    key: const ValueKey('accent-sv-pad'),
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (details) =>
                        _setSaturationValue(details.localPosition, size),
                    onPanUpdate: (details) =>
                        _setSaturationValue(details.localPosition, size),
                    child: SizedBox(
                      width: size.width,
                      height: size.height,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: ColoredBox(
                              color: HSVColor.fromAHSV(
                                1,
                                _hsv.hue,
                                1,
                                1,
                              ).toColor(),
                            ),
                          ),
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white,
                                    Colors.white.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.transparent, Colors.black],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: knobX,
                            top: knobY,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 5,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Тон',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_hsv.hue.round()}°',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 30,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final thumbX = (_hsv.hue / 359.9 * width - 11)
                      .clamp(0.0, width - 22)
                      .toDouble();
                  return GestureDetector(
                    key: const ValueKey('accent-hue-bar'),
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (details) =>
                        _setHue(details.localPosition.dx / width),
                    onPanUpdate: (details) =>
                        _setHue(details.localPosition.dx / width),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 5,
                          height: 20,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(99),
                              gradient: LinearGradient(
                                colors: [
                                  for (var step = 0; step <= 12; step++)
                                    HSVColor.fromAHSV(
                                      1,
                                      (step * 30.0) % 360,
                                      1,
                                      1,
                                    ).toColor(),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: thumbX,
                          top: 0,
                          child: Container(
                            width: 22,
                            height: 30,
                            decoration: BoxDecoration(
                              color: HSVColor.fromAHSV(
                                1,
                                _hsv.hue,
                                1,
                                1,
                              ).toColor(),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 5,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Цвет применяется к кнопкам, выбранным вкладкам, '
              'переключателям и графикам.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Отмена'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('apply-custom-accent'),
                    onPressed: () =>
                        Navigator.of(context).pop(palette.seedColor),
                    child: const Text('Применить'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
