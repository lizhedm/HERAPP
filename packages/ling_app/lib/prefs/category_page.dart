import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('分类管理')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _edit(context),
      icon: const Icon(Icons.add),
      label: const Text('新增分类'),
    ),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          for (final category in store.visibleCategories)
            ListTile(
              title: Text(category.name),
              onTap: () => _edit(context, category),
              trailing: IconButton(
                tooltip: '删除分类',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, category),
              ),
            ),
          const ListTile(
            title: Text('内置分类'),
            subtitle: Text('系统分类可选择，不可编辑或删除'),
          ),
          for (final category in core.PreferenceCategory.values)
            ListTile(title: Text(category.label)),
        ],
      ),
    ),
  );
}
