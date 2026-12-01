import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../theme/ling_theme.dart';
import '../widgets/parts/ling_parts.dart';
import 'preference_store.dart';

class CategoryPage extends StatelessWidget {
  const CategoryPage({super.key, required this.store});
  final PreferenceStore store;
  Future<void> _edit(
    BuildContext context, [
    CustomPreferenceCategory? existing,
  ]) async {
    var draft = existing?.name ?? '';
    final name = await showLingDialog<String>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => LingStyledDialog(
          title: Text(existing == null ? '新增分类' : '编辑分类'),
          content: TextFormField(
            key: const ValueKey('category-name'),
            initialValue: draft,
            autofocus: true,
            decoration: const InputDecoration(labelText: '分类名称'),
            onChanged: (value) => refresh(() => draft = value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: draft.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialog, draft.trim()),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (name == null || !context.mounted) return;
    await store.saveCategory(
      CustomPreferenceCategory(
        id: existing?.id ?? store.newId(),
        name: name,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    CustomPreferenceCategory category,
  ) async {
    final confirm = await showLingDialog<bool>(
      context: context,
      builder: (dialog) => LingStyledDialog(
        title: Text('删除「${category.name}」'),
        content: const Text('使用该分类的喜好会重置为「其他」。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirm == true) await store.deleteCategory(category);
  }

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return LingWallpaper(
      child: Scaffold(
        backgroundColor: palette.pageBackground,
        appBar: AppBar(
          title: const Text('选择分类'),
          backgroundColor: palette.pageBackground,
        ),
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
            children: [
              Row(
                children: [
                  Text('内置分类', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(width: 7),
                  Text('${core.PreferenceCategory.values.length}'),
                  const Spacer(),
                  const Text('不可编辑'),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in core.PreferenceCategory.values)
                    ActionChip(
                      key: ValueKey('category-builtin-${category.name}'),
                      label: Text(category.label),
                      onPressed: () => Navigator.pop(context, category.name),
                    ),
                ],
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Text('我的分类', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(width: 7),
                  Text('${store.visibleCategories.length}'),
                ],
              ),
              const SizedBox(height: 8),
              for (final category in store.visibleCategories)
                ListTile(
                  key: ValueKey('category-custom-${category.id}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(category.name),
                  onTap: () => Navigator.pop(context, 'custom:${category.id}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: '重命名',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _edit(context, category),
                      ),
                      IconButton(
                        tooltip: '删除分类',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(context, category),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _edit(context),
                icon: const Icon(Icons.add),
                label: const Text('新增分类'),
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_outlined,
                    size: 18,
                    color: palette.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('删除自定义分类后'),
                        Text('使用该分类的喜好条目会重置为「其他」，条目本身不会删除。'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
