import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/design/design_surface_io.dart';

void main() {
  test('Android release 与预览均使用原生 Flutter 页面，不启用 WebView 设计壳', () {
    expect(
      shouldUseDesignSurface(
        isAndroid: true,
        release: true,
        preview: false,
      ),
      isFalse,
    );
    expect(
      shouldUseDesignSurface(
        isAndroid: true,
        release: false,
        preview: true,
      ),
      isFalse,
    );
  });
}
