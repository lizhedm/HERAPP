import 'package:material_ui/material_ui.dart';
import 'package:ling_core/ling_core.dart' as core;

import 'design_page.dart';

const useDesignSurface = false;

class DesignSurface extends StatelessWidget {
  const DesignSurface({super.key, required this.page, required this.theme});
  final DesignPage page;
  final core.Theme theme;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
