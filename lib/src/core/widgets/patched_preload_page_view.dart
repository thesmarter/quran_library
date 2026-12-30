part of '/quran.dart';

/// نسخة مُعدّلة من [PreloadPageView] تدعم [padEnds].
///
/// الحزمة الأصلية (preload_page_view 0.2.0) لا تمرر `padEnds` إلى
/// [SliverFillViewport]، فالقيمة الافتراضية `true` تُسبب هامشاً يجعل
/// `viewportFraction: 0.5` يعرض 1.5 صفحة بدل 2.
///
/// عند `padEnds: false`، تُعرض الصفحات بدون هامش إضافي.
class PatchedPreloadPageView extends StatefulWidget {
  PatchedPreloadPageView.builder({
    super.key,
    this.scrollDirection = Axis.horizontal,
    this.reverse = false,
    PreloadPageController? controller,
    this.physics,
    this.pageSnapping = true,
    this.onPageChanged,
    required IndexedWidgetBuilder itemBuilder,
    int? itemCount,
    this.preloadPagesCount = 1,
    this.padEnds = true,
  })  : controller = controller ?? PreloadPageController(),
        childrenDelegate =
            SliverChildBuilderDelegate(itemBuilder, childCount: itemCount);

  final Axis scrollDirection;
  final bool reverse;
  final PreloadPageController controller;
  final ScrollPhysics? physics;
  final bool pageSnapping;
  final ValueChanged<int>? onPageChanged;
  final SliverChildDelegate childrenDelegate;
  final int preloadPagesCount;

  /// عند false، لا يُضاف هامش قبل أول عنصر وبعد آخر عنصر.
  final bool padEnds;

  @override
  State<PatchedPreloadPageView> createState() => _PatchedPreloadPageViewState();
}

class _PatchedPreloadPageViewState extends State<PatchedPreloadPageView> {
  int _lastReportedPage = 0;

  /// آخر صفحة مرصودة من مستمع المتحكّم (يلتقط حتى التصحيحات الصامتة بلا
  /// إشعارات تمرير مثل `forcePixels`). عند الفك يكون موضع الطفل قد
  /// فُنِّك من المتحكّم، فلا يبقى إلا هذه القيمة المسجّلة.
  int? _lastKnownPage;

  @override
  void initState() {
    super.initState();
    _lastReportedPage = widget.controller.initialPage;
    _lastKnownPage = _lastReportedPage;
    widget.controller.addListener(_recordControllerPage);
  }

  void _recordControllerPage() {
    final page = _pageOf(widget.controller);
    if (page != null) _lastKnownPage = page;
  }

  @override
  void didUpdateWidget(PatchedPreloadPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      // المتحكّم استُبدل (إعادة إنشاء عند تبديل وضع العرض/النسبة/قفز
      // لهدف): قيمة `initialPage` الجديدة هي الصفحة المعروضة عند الربط،
      // فزامِن كشف التكرار معها وإلا كُتمت تقليبة لاحقة تساوي القيمة القديمة.
      oldWidget.controller.removeListener(_recordControllerPage);
      _lastReportedPage =
          _pageOf(widget.controller) ?? widget.controller.initialPage;
      _lastKnownPage = _lastReportedPage;
      widget.controller.addListener(_recordControllerPage);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_recordControllerPage);
    // شبكة أمان أخيرة: أي صفحة مستقرة لم تُبلَّغ بعد (مثلًا صُحّح موضعها
    // صامتًا بلا إشعار تمرير، أو خرج القارئ أثناء الاستقرار) تصل المضيف
    // الآن — من المتحكّم إن كان مرتبطًا بعد، وإلا من آخر قيمة مرصودة.
    final currentPage = _pageOf(widget.controller) ?? _lastKnownPage;
    if (currentPage != null &&
        currentPage != _lastReportedPage &&
        widget.onPageChanged != null) {
      _lastReportedPage = currentPage;
      widget.onPageChanged!(currentPage);
    }
    super.dispose();
  }

  /// الصفحة الحالية المقرّبة من [controller]، أو null إن لم يكن مرتبطًا
  /// بعد/أثناء فك الارتباط أو مرتبطًا بأكثر من عرض (قراءة `page` تفرض
  /// ارتباطًا وحيدًا).
  int? _pageOf(PreloadPageController controller) {
    if (!controller.hasClients) return null;
    try {
      return controller.page?.round();
    } catch (_) {
      return null;
    }
  }

  AxisDirection _getDirection(BuildContext context) {
    switch (widget.scrollDirection) {
      case Axis.horizontal:
        assert(debugCheckHasDirectionality(context));
        final TextDirection textDirection = Directionality.of(context);
        final AxisDirection axisDirection =
            textDirectionToAxisDirection(textDirection);
        return widget.reverse
            ? flipAxisDirection(axisDirection)
            : axisDirection;
      case Axis.vertical:
        return widget.reverse ? AxisDirection.up : AxisDirection.down;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AxisDirection axisDirection = _getDirection(context);
    final ScrollPhysics? physics = widget.pageSnapping
        ? const PageScrollPhysics().applyTo(widget.physics)
        : widget.physics;

    final int preload = widget.preloadPagesCount;

    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        if (notification.depth == 0 &&
            widget.onPageChanged != null &&
            (notification is ScrollUpdateNotification ||
                notification is ScrollEndNotification)) {
          // نستخدم controller.page مباشرة بدل PageMetrics لتجنب
          // تعارض الأسماء بين Flutter و preload_page_view.
          // إشعار نهاية التمرير هو مرجع الصفحة المستقرة أخيرًا: يلتقط أي
          // تصحيح موضع تم بلا تحديثات متعاقبة (كتم طابع/تصحيح أبعاد) قبل
          // أن يخرج القارئ، وكشف التكرار نفسه يمنع أي إبلاغ مزدوج.
          final int currentPage =
              _pageOf(widget.controller) ?? _lastReportedPage;
          if (currentPage != _lastReportedPage) {
            _lastReportedPage = currentPage;
            widget.onPageChanged!(currentPage);
          }
        }
        return false;
      },
      child: Scrollable(
        axisDirection: axisDirection,
        controller: widget.controller,
        physics: physics,
        viewportBuilder: (BuildContext context, ViewportOffset position) {
          return Viewport(
            scrollCacheExtent: ScrollCacheExtent.pixels(preload < 1
                ? 0
                : (preload == 1
                    ? 1
                    : widget.scrollDirection == Axis.horizontal
                        ? MediaQuery.of(context).size.width * preload - 1
                        : MediaQuery.of(context).size.height * preload - 1)),
            axisDirection: axisDirection,
            offset: position,
            slivers: <Widget>[
              SliverFillViewport(
                viewportFraction: widget.controller.viewportFraction,
                padEnds: widget.padEnds,
                delegate: widget.childrenDelegate,
              ),
            ],
          );
        },
      ),
    );
  }
}
