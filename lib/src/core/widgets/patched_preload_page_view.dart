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
        ? PageTurnScrollPhysics(
            viewportFraction: widget.controller.viewportFraction,
          ).applyTo(widget.physics)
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

/// فيزياء تقليب بعتبة اتجاهية أقل من الافتراضية.
///
/// [PageScrollPhysics] القياسية عند الإفلات بسرعة شبه صفرية تستقر على
/// أقرب صفحة، فلا تقلب إلا بعد تجاوز نصف عرض الصفحة. سحبة الإصبع
/// البطيئة المتأنية (التي يتباطأ فيها الإصبع قبل الرفع) تنتهي عمليًا
/// بسرعة صفرية، فيضطر القارئ لسحب شبه كامل العرض حتى تقلب الصفحة —
/// بينما في المحاكي تكون سحبات الفأرة سريعة فتعمل قاعدة السرعة
/// وتقلب بمسافة قصيرة. هذه الفيزياء تبقي قاعدة السرعة كما هي عند
/// الرميات السريعة، وتخفض عتبة المسافة عند الإفلات البطيء إلى
/// [dragThreshold] من عرض الصفحة في اتجاه السحب.
class PageTurnScrollPhysics extends PageScrollPhysics {
  const PageTurnScrollPhysics({super.parent, this.viewportFraction = 1.0});

  /// كسر عرض الصفحة الذي يكفي للتقليب عند الإفلات بسرعة صفرية تقريبًا.
  static const double dragThreshold = 0.30;

  /// نسبة عرض الصفحة من الشاشة (من متحكّم الصفحات: 1.0 أو 0.5 للصفحتين).
  final double viewportFraction;

  @override
  PageTurnScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return PageTurnScrollPhysics(
      parent: buildParent(ancestor),
      viewportFraction: viewportFraction,
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final double pageExtent = position.viewportDimension * viewportFraction;
    if (pageExtent <= 0 || position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final Tolerance tolerance = toleranceFor(position);
    final double pageFloat = position.pixels / pageExtent;
    final int targetPage;
    if (velocity > tolerance.velocity) {
      targetPage = (pageFloat + 0.5).round();
    } else if (velocity < -tolerance.velocity) {
      targetPage = (pageFloat - 0.5).round();
    } else {
      // إفلات بطيء: العتبة الاتجاهية بدل أقرب صفحة. اتجاه النية من
      // إشارة السرعة الصغيرة المتبقية عند الرفع (إصبع ما زال يتحرك
      // ببطء أخيرًا)، وعند الصفر التام يُحسم بالأقرب كالقياسية.
      final int base = pageFloat.floor();
      final double frac = pageFloat - base;
      if (velocity > 0) {
        targetPage = frac > dragThreshold ? base + 1 : base;
      } else if (velocity < 0) {
        targetPage = (1 - frac) > dragThreshold ? base : base + 1;
      } else {
        targetPage = pageFloat.round();
      }
    }
    final int maxPage = (position.maxScrollExtent / pageExtent).round();
    final double targetPixels =
        targetPage.clamp(0, maxPage).toDouble() * pageExtent;
    if (targetPixels == position.pixels) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      targetPixels,
      velocity,
      tolerance: tolerance,
    );
  }
}
