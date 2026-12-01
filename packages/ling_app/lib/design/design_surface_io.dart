import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import 'design_page.dart';

/// IO 平台（Android、iOS、桌面）统一使用原生 Flutter 页面。
/// WebView 设计壳曾用于承载设计稿 CSS，但在 Android 页面切换和输入时会产生明显卡顿。
bool shouldUseDesignSurface({
  required bool isAndroid,
  required bool release,
  required bool preview,
}) => false;

const useDesignSurface = false;

/// 保留类型兼容旧的设计稿分支；原生平台不会实例化 WebView。
class DesignSurface extends StatelessWidget {
  const DesignSurface({super.key, required this.page, required this.theme});

  final DesignPage page;
  final core.Theme theme;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
