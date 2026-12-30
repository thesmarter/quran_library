import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:preload_page_view/preload_page_view.dart';
import 'package:quran_library/quran.dart';

/// اختبارات سلوك الإبلاغ عن الصفحة في [PatchedPreloadPageView]:
/// مصدر حفظ «آخر صفحة» في كل أوضاع العرض. regression مستهدف:
/// صفحة مستقرة أخيرة كانت تُفقد عند الخروج (لا إبلاغ عند نهاية التمرير
/// ولا عند الفك، وكشف تكرار بمتحكّم مستبدَل بقيمة قديمة).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget harness(
    PreloadPageController controller,
    List<int> reported, {
    int itemCount = 30,
  }) {
    return WidgetsApp(
      color: const Color(0xFF000000),
      builder: (_, __) => PageStorage(
        // WidgetsApp لا تزرع PageStorage (MaterialApp تفعل) والـ Scrollable يحتاجها.
        bucket: PageStorageBucket(),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: DefaultTextStyle(
            style: const TextStyle(fontSize: 14),
            child: PatchedPreloadPageView.builder(
              controller: controller,
              itemCount: itemCount,
              padEnds: false,
              preloadPagesCount: 1,
              onPageChanged: reported.add,
              itemBuilder: (_, index) => Container(
                key: ValueKey(index),
                alignment: Alignment.center,
                child: Text('$index'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('jumpToPage يُبلّغ الصفحة المستقرة مرة واحدة رغم Update+End',
      (tester) async {
    final reported = <int>[];
    final controller = PreloadPageController(initialPage: 19);
    addTearDown(controller.dispose);

    await tester.pumpWidget(harness(controller, reported));
    await tester.pumpAndSettle();
    expect(reported, isEmpty, reason: 'لا إبلاغ بلا تغيير صفحة');

    controller.jumpToPage(21);
    await tester.pumpAndSettle();

    expect(reported, [21]);
  });

  testWidgets('animateToPage يُبلّغ الصفحة النهائية دون تكرار متتالٍ',
      (tester) async {
    final reported = <int>[];
    final controller = PreloadPageController(initialPage: 19);
    addTearDown(controller.dispose);

    await tester.pumpWidget(harness(controller, reported));
    await tester.pumpAndSettle();

    // لا تنتظر مستقبل الحركة قبل ضخ الإطارات (يعلّق في FakeAsync):
    // شغّلها، اضخ حتى الاستقرار، ثم انتظر اكتمالها.
    final animation = controller.animateToPage(
      23,
      duration: const Duration(milliseconds: 300),
      curve: Curves.linear,
    );
    await tester.pumpAndSettle();
    await animation;

    expect(reported, isNotEmpty);
    expect(reported.last, 23);
    for (var i = 1; i < reported.length; i++) {
      expect(reported[i], isNot(reported[i - 1]),
          reason: 'لا إبلاغ مزدوج عن نفس الصفحة: $reported');
    }
  });

  testWidgets('تبديل المتحكّم يُزامن كشف التكرار ولا يكتم الصفحة التالية',
      (tester) async {
    final reported = <int>[];
    final controllerA = PreloadPageController(initialPage: 19);
    final controllerB = PreloadPageController(initialPage: 21);
    addTearDown(controllerA.dispose);
    addTearDown(controllerB.dispose);

    await tester.pumpWidget(harness(controllerA, reported));
    await tester.pumpAndSettle();

    await tester.pumpWidget(harness(controllerB, reported));
    await tester.pumpAndSettle();
    reported.clear();

    // القفز إلى صفحة المتحكّم الجديد نفسها لا يُبلّغ (مُزامَن سلفًا)،
    // والصفحة التالية تصل حتمًا — كانت تُكتم بقيمة _lastReported القديمة.
    controllerB.jumpToPage(21);
    await tester.pumpAndSettle();
    expect(reported, isEmpty);

    controllerB.jumpToPage(22);
    await tester.pumpAndSettle();
    expect(reported, [22]);
  });

  testWidgets('dispose يُبلّغ صفحة مستقرة لم يصل عنها أي إشعار',
      (tester) async {
    final reported = <int>[];
    final controller = PreloadPageController(initialPage: 19);
    addTearDown(controller.dispose);

    await tester.pumpWidget(harness(controller, reported));
    await tester.pumpAndSettle();

    // تصحيح موضع صامت (كما يحدث عند تغيّر الأبعاد/النسبة): الصفحة
    // المعروضة تصبح 21 دون أي ScrollUpdate/ScrollEnd.
    final position = controller.position;
    // مقصود: محاكاة تصحيح موضع صامت بلا إشعارات تمرير.
    // ignore: invalid_use_of_protected_member
    position.forcePixels(21 * position.viewportDimension);
    await tester.pump();
    expect(reported, isEmpty, reason: 'لا إشعار بعد، والحفظ لم يحدث بعد');
    expect(controller.page?.round(), 21);

    await tester.pumpWidget(WidgetsApp(
      color: const Color(0xFF000000),
      builder: (_, __) => const SizedBox.shrink(),
    ));

    expect(reported, [21], reason: 'الفكّ أبلغ بالصفحة المستقرة الأخيرة');
  });

  testWidgets('dispose بعد استقرار مُبلَّغ لا يُبلّغ مجددًا', (tester) async {
    final reported = <int>[];
    final controller = PreloadPageController(initialPage: 19);
    addTearDown(controller.dispose);

    await tester.pumpWidget(harness(controller, reported));
    await tester.pumpAndSettle();
    controller.jumpToPage(21);
    await tester.pumpAndSettle();
    expect(reported, [21]);

    await tester.pumpWidget(WidgetsApp(
      color: const Color(0xFF000000),
      builder: (_, __) => const SizedBox.shrink(),
    ));
    expect(reported, [21]);
  });
}
