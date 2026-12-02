import 'package:material_ui/material_ui.dart';

import '../gate/password_gate.dart';
import '../theme/ling_theme.dart';
import '../widgets/parts/ling_parts.dart';

Future<bool> confirmHideContent(BuildContext context) async =>
    await LingDialog.confirm(
      context,
      title: '隐藏聊天记录？',
      body: '隐藏后，日详情将不再显示消息内容。',
      confirm: '确认隐藏',
    ) ??
    false;

/// 聊天记录可见性。只影响展示，状态留在本机，与门禁密码分开计数（需求 12.4）。
class ContentVisibility extends ChangeNotifier {
  ContentVisibility({PasswordGate? gate, this.hidden = false, this.onChanged})
    : gate = gate ?? PasswordGate(grace: Duration.zero);

  final PasswordGate gate;
  final ValueChanged<bool>? onChanged;
  bool hidden;

  void setHidden(bool value) {
    if (hidden == value) return;
    hidden = value;
    onChanged?.call(value);
    notifyListeners();
  }
}

/// 校验内容密码。通过后才允许切换可见性，未通过保持原状态。
class VisibilityCheckPage extends StatelessWidget {
  const VisibilityCheckPage({
    super.key,
    required this.visibility,
    this.returnOnSuccess = false,
  });

  final ContentVisibility visibility;

  final bool returnOnSuccess;

  void _complete(BuildContext context) {
    if (returnOnSuccess) {
      Navigator.of(context).pop(true);
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          key: const ValueKey('visibility-switch'),
          appBar: AppBar(title: const Text('聊天记录可见性')),
          body: VisibilitySwitch(
            visibility: visibility,
            onDone: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Scaffold(
      key: const ValueKey('visibility-check'),
      backgroundColor: palette.pageBackground,
      appBar: AppBar(title: const Text('验证内容密码')),
      body: PasswordGateForm(
        gate: visibility.gate,
        contentPassword: true,
        onUnlocked: () => _complete(context),
      ),
    );
  }
}

class VisibilitySwitch extends StatelessWidget {
  const VisibilitySwitch({
    super.key,
    required this.visibility,
    required this.onDone,
  });

  final ContentVisibility visibility;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      key: const ValueKey('visibility-toggle'),
      title: Text(visibility.hidden ? '不可见' : '可见'),
      subtitle: const Text('聊天记录当前设为不可见时，日详情不展示消息内容'),
      value: !visibility.hidden,
      onChanged: (visible) async {
        if (!visible && !visibility.hidden) {
          if (!await confirmHideContent(context) || !context.mounted) return;
        }
        visibility.setHidden(!visible);
        onDone();
      },
    );
  }
}
