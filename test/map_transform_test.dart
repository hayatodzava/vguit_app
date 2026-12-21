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

    test('на максимальном зуме правый край и аудитория 405 достижимы', () {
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
      expect(bounded.toScreen(const Offset(1797, 0)).dx, closeTo(360, 0.001));
      expect(room405.dx, inInclusiveRange(0, 360));
    });

    test('вписанный план нельзя сдвинуть в пустой экран', () {
      const fitted = MapTransform(viewportSize: phone, imageSize: image);

      final shifted = fitted
          .copyWith(offset: const Offset(50000, -50000))
          .clampOffset();

      expect(shifted.offset, Offset.zero);
      expect(
        shifted.toScreen(const Offset(898.5, 557)),
        const Offset(180, 300),
      );
    });

    test('после поворота и увеличения план остаётся в границах экрана', () {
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

        expect(minX, lessThanOrEqualTo(0.001));
        expect(maxX, greaterThanOrEqualTo(359.999));
        expect(minY, lessThanOrEqualTo(0.001));
        expect(maxY, greaterThanOrEqualTo(599.999));
      }
    });
  });

  test('нулевой вьюпорт не даёт NaN и бесконечностей', () {
    const transform = MapTransform(viewportSize: Size.zero, imageSize: image);
    expect(transform.fitScale.isFinite, isTrue);
    expect(transform.toScreen(Offset.zero).dx.isFinite, isTrue);
  });
}
