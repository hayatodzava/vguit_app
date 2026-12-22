import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vguit_app/models/map_transform.dart';

void main() {
  const viewport = Size(1000, 600);
  // Пропорции реального плана: 1797 x 1114.
  const image = Size(1797, 1114);

  test('вписанный план занимает максимально возможную площадь', () {
    const transform = MapTransform(viewportSize: viewport, imageSize: image);
    expect(transform.fitScale, closeTo(600 / 1114, 1e-9));
    expect(transform.total, closeTo(transform.fitScale, 1e-9));
  });

  test('центр плана попадает в центр экрана', () {
    const transform = MapTransform(viewportSize: viewport, imageSize: image);
    final center = Offset(image.width / 2, image.height / 2);
    expect(
      transform.toScreen(center),
      offsetMoreOrLessEquals(viewport.center(Offset.zero)),
    );
  });

  test('экран -> план -> экран возвращает исходную точку', () {
    for (final sample in <MapTransform>[
      const MapTransform(viewportSize: viewport, imageSize: image),
      const MapTransform(
        viewportSize: viewport,
        imageSize: image,
        scale: 2.7,
        rotation: 0.42,
        offset: Offset(-130, 64),
      ),
      const MapTransform(
        viewportSize: viewport,
        imageSize: image,
        scale: 0.5,
        rotation: -1.1,
        offset: Offset(80, -220),
      ),
    ]) {
      for (final point in const <Offset>[
        Offset.zero,
        Offset(1797, 1114),
        Offset(450, 820),
        Offset(1300, 200),
      ]) {
        final screen = sample.toScreen(point);
        final back = sample.toMap(screen);
        expect(back.dx, closeTo(point.dx, 0.001));
        expect(back.dy, closeTo(point.dy, 0.001));
      }
    }
  });

  test('anchor оставляет точку плана под пальцем', () {
    const start = MapTransform(viewportSize: viewport, imageSize: image);
    const finger = Offset(320, 180);
    final mapPoint = start.toMap(finger);

    final next = start
        .copyWith(scale: 3.2, rotation: 0.8)
        .anchor(mapPoint: mapPoint, screenPoint: finger);

    expect(
      next.toScreen(mapPoint),
      offsetMoreOrLessEquals(finger, epsilon: 0.001),
    );
    expect(next.scale, 3.2);
  });

  test('zoomedBy ограничивает масштаб и держит центр', () {
    const start = MapTransform(viewportSize: viewport, imageSize: image);
    final zoomedIn = start.zoomedBy(100);
    expect(zoomedIn.scale, MapTransform.maxScale);

    final zoomedOut = start.zoomedBy(0.001);
    expect(zoomedOut.scale, MapTransform.minScale);

    final center = start.toMap(start.screenCenter);
    expect(
      zoomedIn.toScreen(center),
      offsetMoreOrLessEquals(start.screenCenter, epsilon: 0.001),
    );
  });

  test('reset возвращает исходный вид', () {
    const moved = MapTransform(
      viewportSize: viewport,
      imageSize: image,
      scale: 2,
      rotation: 1,
      offset: Offset(50, 50),
    );
    const fresh = MapTransform(viewportSize: viewport, imageSize: image);
    final reset = moved.reset;
    expect(reset.isDefault, isTrue);
    expect(
      reset.toScreen(const Offset(0, 0)),
      offsetMoreOrLessEquals(fresh.toScreen(const Offset(0, 0))),
    );
  });

  group('границы панорамирования', () {
    // Экран телефона и реальный план 5-го этажа.
    const phone = Size(360, 600);
    const image = Size(1797, 1114);

    test('на максимальном зуме крайние аудитории можно подвести к центру', () {
      const zoomed = MapTransform(
        viewportSize: phone,
        imageSize: image,
        scale: MapTransform.maxScale,
      );
      final bounded = zoomed
          .copyWith(offset: const Offset(-100000, 0))
          .clampOffset();
      final room405 = bounded.toScreen(const Offset(1763, 1076));

      expect(bounded.offset.dx, lessThan(-1000));
      expect(room405.dx, inInclusiveRange(0, 360));
      final centered = zoomed
          .anchor(
            mapPoint: const Offset(1763, 1076),
            screenPoint: phone.center(Offset.zero),
          )
          .clampOffset();
      expect(
        centered.toScreen(const Offset(1763, 1076)).dx,
        closeTo(phone.width / 2, 0.001),
      );
    });

    test('вписанный план листается в обе стороны и остаётся видимым', () {
      const fitted = MapTransform(viewportSize: phone, imageSize: image);

      final rightDown = fitted
          .copyWith(offset: const Offset(50000, 50000))
          .clampOffset();
      final leftUp = fitted
          .copyWith(offset: const Offset(-50000, -50000))
          .clampOffset();

      expect(rightDown.offset.dx, greaterThan(100));
      expect(rightDown.offset.dy, greaterThan(100));
      expect(leftUp.offset.dx, lessThan(-100));
      expect(leftUp.offset.dy, lessThan(-100));
      for (final transformed in <MapTransform>[rightDown, leftUp]) {
        final topLeft = transformed.toScreen(Offset.zero);
        final topRight = transformed.toScreen(const Offset(1797, 0));
        final bottomLeft = transformed.toScreen(const Offset(0, 1114));
        expect(topRight.dx - topLeft.dx, closeTo(360, 0.001));
        expect(bottomLeft.dy - topLeft.dy, greaterThanOrEqualTo(200));
        expect(topRight.dx > 0 && topLeft.dx < phone.width, isTrue);
        expect(bottomLeft.dy > 0 && topLeft.dy < phone.height, isTrue);
      }
    });

    test('после поворота и увеличения видима достаточная часть плана', () {
      const rotated = MapTransform(
        viewportSize: phone,
        imageSize: image,
        scale: 3.2,
        rotation: 0.75,
      );

      for (final candidate in const <Offset>[
        Offset(-100000, -100000),
        Offset(100000, 100000),
        Offset(-100000, 100000),
      ]) {
        final bounded = rotated.copyWith(offset: candidate).clampOffset();
        final corners = <Offset>[
          for (final corner in const <Offset>[
            Offset.zero,
            Offset(1797, 0),
            Offset(1797, 1114),
            Offset(0, 1114),
          ])
            bounded.toScreen(corner),
        ];
        final minX = corners.map((p) => p.dx).reduce((a, b) => a < b ? a : b);
        final maxX = corners.map((p) => p.dx).reduce((a, b) => a > b ? a : b);
        final minY = corners.map((p) => p.dy).reduce((a, b) => a < b ? a : b);
        final maxY = corners.map((p) => p.dy).reduce((a, b) => a > b ? a : b);

        final totalWidth = maxX - minX;
        final totalHeight = maxY - minY;
        final visibleWidth = math.min(maxX, phone.width) - math.max(minX, 0.0);
        final visibleHeight =
            math.min(maxY, phone.height) - math.max(minY, 0.0);
        expect(
          visibleWidth,
          greaterThanOrEqualTo(
            math.min(
                  totalWidth,
                  phone.width * MapTransform.minVisibleFraction,
                ) -
                0.01,
          ),
        );
        expect(
          visibleHeight,
          greaterThanOrEqualTo(
            math.min(
                  totalHeight,
                  phone.height * MapTransform.minVisibleFraction,
                ) -
                0.01,
          ),
        );
      }
    });
  });

  test('нулевой вьюпорт не даёт NaN и бесконечностей', () {
    const transform = MapTransform(viewportSize: Size.zero, imageSize: image);
    expect(transform.fitScale.isFinite, isTrue);
    expect(transform.toScreen(Offset.zero).dx.isFinite, isTrue);
  });
}
