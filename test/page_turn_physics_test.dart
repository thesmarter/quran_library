import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_library/quran.dart';

/// فيزياء التقليب: عند الإفلات البطيء (سرعة ≈ 0) تكفي سحبة
/// [PageTurnScrollPhysics.dragThreshold] من عرض الصفحة للتقليب،
/// بدل تجاوز نصف الصفحة كما في [PageScrollPhysics] القياسية.
void main() {
  const viewport = 800.0;

  ScrollMetrics metricsFor(double pixels, {double fraction = 1.0}) {
    return FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 603 * viewport * fraction,
      pixels: pixels,
      viewportDimension: viewport,
      axisDirection: AxisDirection.right,
      devicePixelRatio: 1.0,
    );
  }

  /// موضع الاستقرار النهائي للمحاكاة (بكسلات).
  double settledPixels(
      PageTurnScrollPhysics physics, ScrollMetrics m, double v) {
    final sim = physics.createBallisticSimulation(m, v);
    expect(sim, isNotNull, reason: 'يجب أن توجد محاكاة استقرار');
    return sim!.x(10);
  }

  const physics = PageTurnScrollPhysics();

  // سرعة ±10: إفلات بطيء ما زال فيه الإصبع متحركًا باتجاه السحب
  // (دون عتبة الرمية tolerance)، وهو حال السحب المتأني الحقيقي.
  test('إفلات بطيء بعد ٣٥٪ للأمام يقلب للصفحة التالية', () {
    final m = metricsFor(41.35 * viewport);
    expect(settledPixels(physics, m, 10), closeTo(42 * viewport, 2));
  });

  test('إفلات بطيء بعد ٢٠٪ للأمام يبقى في الصفحة الحالية', () {
    final m = metricsFor(41.20 * viewport);
    expect(settledPixels(physics, m, 10), closeTo(41 * viewport, 2));
  });

  test('إفلات بطيء بعد ٣٥٪ للخلف يقلب للصفحة السابقة', () {
    // من الصفحة ٤٢ (فهرس ٤١) سحب للخلف ٣٥٪: الموضع ٤٠٫٦٥
    final m = metricsFor(40.65 * viewport);
    expect(settledPixels(physics, m, -10), closeTo(40 * viewport, 2));
  });

  test('إفلات بطيء بعد ٢٠٪ للخلف يبقى في الصفحة الحالية', () {
    final m = metricsFor(40.80 * viewport);
    expect(settledPixels(physics, m, -10), closeTo(41 * viewport, 2));
  });

  test('رمية سريعة قصيرة المسافة تقلب كالقياسية', () {
    final forward = metricsFor(41.10 * viewport);
    expect(settledPixels(physics, forward, 800), closeTo(42 * viewport, 2));

    final backward = metricsFor(41.90 * viewport);
    expect(settledPixels(physics, backward, -800), closeTo(41 * viewport, 2));
  });

  test('عند الاستقرار التام لا محاكاة (لا قفز)', () {
    final m = metricsFor(41 * viewport);
    expect(physics.createBallisticSimulation(m, 0), isNull);
  });

  test('نسبة الصفحتين ٠٫٥: العتبة محسوبة على امتداد الصفحة لا الشاشة', () {
    const dual = PageTurnScrollPhysics(viewportFraction: 0.5);
    final m = metricsFor(41.35 * viewport * 0.5, fraction: 0.5);
    expect(
      settledPixels(dual, m, 10),
      closeTo(42 * viewport * 0.5, 2),
      reason: '٣٥٪ من الصفحة (نصف الشاشة) تكفي للتقليب',
    );
  });

  test('applyTo يحتفظ بالنسبة', () {
    final applied = const PageTurnScrollPhysics(viewportFraction: 0.5)
        .applyTo(const ClampingScrollPhysics());
    expect(applied, isA<PageTurnScrollPhysics>());
    expect(applied.viewportFraction, 0.5);
  });
}
