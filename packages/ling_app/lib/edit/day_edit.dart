import 'package:material_ui/material_ui.dart';

import '../design/design_page.dart';
import '../design/design_surface.dart';
import '../theme/ling_theme.dart';
import '../widgets/parts/ling_parts.dart';

/// 编辑一句话总结与小本本共用的页面。上限、超限提示与未保存确认由调用方给出（需求 4.8、4.9）。
class TextEditPage extends StatefulWidget {
  const TextEditPage({
    super.key,
    required this.title,
    required this.initial,
    required this.limit,
    required this.limitHint,
    required this.abandonPrompt,
    this.subtitle,
    this.formContext = '',
    this.restoreText,
    this.onSave,
  });

  final String title;
  final String initial;
  final int limit;
  final String limitHint;
  final String abandonPrompt;
  final String? subtitle;
  final String formContext;

  /// 非空时显示「恢复为 AI 总结」。为空字符串表示 AI 总结为空，按钮禁用。
  final String? restoreText;
  final ValueChanged<String>? onSave;

  @override
  State<TextEditPage> createState() => _TextEditPageState();
}

class _TextEditPageState extends State<TextEditPage> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  var _over = false;
  late final _overlay = DesignOverlay(() {
    if (mounted) setState(() {});
  });
  bool _confirming = false;

  bool get _dirty => _controller.text != widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _back() async {
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    if (_confirming) return;
    _confirming = true;
    final abandon = useDesignSurface
        ? await _overlay.show<bool>(
            (page, close) => designConfirmation(
              page,
              title: widget.restoreText == null ? '小本本尚未保存' : '总结尚未保存',
              message: '确认放弃修改？',
              notes: const ['已输入的内容不会保留'],
              cancel: '继续编辑',
              confirm: '放弃修改',
              onCancel: () => close(false),
              onConfirm: () => close(true),
            ),
          )
        : await showLingDialog<bool>(
            context: context,
            builder: (dialogContext) => LingStyledDialog(
              key: const ValueKey('abandon-dialog'),
              content: Text(widget.abandonPrompt),
              actions: [
                TextButton(
                  key: const ValueKey('abandon-keep'),
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('继续编辑'),
                ),
                TextButton(
                  key: const ValueKey('abandon-discard'),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('放弃修改'),
                ),
              ],
            ),
          );
    _confirming = false;
    if (abandon == true && mounted) Navigator.of(context).pop();
  }

  void _save() {
    if (_controller.text.length > widget.limit) {
      setState(() => _over = true);
      return;
    }
    widget.onSave?.call(_controller.text);
    Navigator.of(context).pop(_controller.text);
  }

  Widget _design(LingPalette palette, bool over) {
    final page = DesignPage('text-edit')
      ..dismiss = _back
      ..formContext = widget.formContext;
    final original = widget.restoreText;
    final label = original == null ? '小本本' : '一句话总结';
    page.html =
        '${designHeader(widget.title, subtitle: widget.subtitle, leading: page.iconButton(designIcon('back'), '返回', _back))}'
        '<div class="content readable">${designField(
          'edit-text',
          label,
          designTextField(page, 'edit-text', _controller.text, (value) => setState(() => _controller.text = value), area: true, invalid: over),
          counter: '${_controller.text.length} / ${widget.limit}',
          error: over ? widget.limitHint : null,
        )}'
        '${original == null ? '<div class="notice">${designIcon('note')}小本本非空时，日卡片显示小本本标记。</div>' : '${page.button('恢复为 AI 总结', original.isEmpty ? null : () => setState(() => _controller.text = original.substring(0, original.length.clamp(0, widget.limit))))}'
                  '<section class="card flat"><h2 class="sec-ttl">AI 原始总结 <b>AI</b></h2>'
                  '<p class="readonly">${designText(original.isEmpty ? '暂无 AI 总结' : original)}</p></section>'}'
        '</div>${designFormFoot(page, _back, over ? null : _save)}';
    _overlay.attach(page);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: DesignSurface(page: page, theme: palette.theme),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final over = _controller.text.length > widget.limit;
    if (useDesignSurface) return _design(palette, over);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: LingWallpaper(
        child: Scaffold(
          key: const ValueKey('text-edit'),
          backgroundColor: palette.pageBackground,
          body: Column(
            children: [
              LingAppBarLarge(
                title: widget.title,
                subtitle: widget.subtitle,
                leading: IconButton(
                  key: const ValueKey('edit-back'),
                  tooltip: '返回',
                  onPressed: _back,
                  icon: const Icon(Icons.arrow_back),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      widget.restoreText == null ? '小本本' : '一句话总结',
                      style: TextStyle(
                        fontFamily: palette.displayFont,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const ValueKey('edit-field'),
                      controller: _controller,
                      maxLines: 6,
                      onTapOutside: (_) =>
                          FocusManager.instance.primaryFocus?.unfocus(),
                      onChanged: (_) => setState(
                        () => _over = _controller.text.length > widget.limit,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: palette.surface,
                        errorText: _over ? widget.limitHint : null,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${_controller.text.length} / ${widget.limit}',
                        key: const ValueKey('edit-count'),
                        style: TextStyle(
                          color: over
                              ? Theme.of(context).colorScheme.error
                              : palette.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (widget.restoreText != null) ...[
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const ValueKey('edit-restore'),
                          onPressed: widget.restoreText!.isEmpty
                              ? null
                              : () => setState(
                                  () => _controller.text = widget.restoreText!
                                      .substring(
                                        0,
                                        widget.restoreText!.length.clamp(
                                          0,
                                          widget.limit,
                                        ),
                                      ),
                                ),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('恢复为 AI 总结'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'AI 原始总结',
                        style: TextStyle(
                          fontFamily: palette.displayFont,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.surfaceContainerLow,
                          border: Border.all(color: palette.outlineVariant),
                          borderRadius: BorderRadius.circular(
                            palette.cardRadius,
                          ),
                        ),
                        child: Text(
                          widget.restoreText!.isEmpty
                              ? '暂无 AI 总结'
                              : widget.restoreText!,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              key: const ValueKey('edit-footer'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  TextButton(onPressed: _back, child: const Text('取消')),
                  const Spacer(),
                  TextButton(
                    key: const ValueKey('edit-save'),
                    onPressed: over ? null : _save,
                    child: const Text('保存'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
