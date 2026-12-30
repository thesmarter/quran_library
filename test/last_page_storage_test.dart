import 'dart:io' as io show Directory;

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:quran_library/quran.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.docsPath);

  final String docsPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => docsPath;
}

/// حفظ «آخر صفحة» في التخزين: العقد الذي تعتمد عليه الاستعادة عند
/// الفتح التالي. regression: آخر صفحة كان يُفقد عند الخروج/القتل.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late io.Directory docs;

  setUpAll(() async {
    docs = await io.Directory.systemTemp.createTemp('quran_lib_last_page_');
    PathProviderPlatform.instance = _FakePathProvider(docs.path);
    await GetStorage.init();
  });

  tearDownAll(() async {
    await GetStorage().erase();
    if (await docs.exists()) await docs.delete(recursive: true);
  });

  setUp(() async {
    await GetStorage().erase();
  });

  test('المستودع يحفظ آخر صفحة ويقرأها', () async {
    final repository = QuranRepository();

    await repository.saveLastPage(22);

    expect(repository.getLastPage(), 22);
  });

  test('saveLastPage على المتحكّم يحدّث الحقل والتخزين فورًا (ذاكرة)',
      () async {
    final ctrl = QuranCtrl();

    ctrl.saveLastPage(21);

    expect(ctrl.lastPage, 21);
    // القراءة من الذاكرة فورية — الاستعادة عند إعادة الفتح داخل نفس
    // الجلسة تعتمد عليها حتى قبل اكتمال تفريغ القرص.
    expect(QuranRepository().getLastPage(), 21);
  });

  test('onClose يحفظ الصفحة الحالية قبل التفكيك', () async {
    await QuranRepository().saveLastPage(20);
    GetInstance().delete<QuranCtrl>(force: true);

    final ctrl = QuranCtrl.instance;
    ctrl.state.currentPageNumber.value = 22;
    ctrl.onClose();

    expect(QuranRepository().getLastPage(), 22);
  });
}
