import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../theme/ling_theme.dart';

/// 门禁的判定结果。有效期内直接放行，错误累计到上限后锁定。
class GateDecision {
  const GateDecision({required this.failures, this.lockedUntil});

  final int failures;
  final DateTime? lockedUntil;

  bool lockedAt(DateTime now) =>
      lockedUntil != null && now.isBefore(lockedUntil!);

  int secondsLeft(DateTime now) {
    final until = lockedUntil;
    if (until == null || !now.isBefore(until)) return 0;
    return until.difference(now).inSeconds +
        (until.difference(now).inMilliseconds % 1000 == 0 ? 0 : 1);
  }
}

/// 密码门禁规则。连续错误 5 次锁定 60 秒；仅后台停留超过宽限时间才重新验证。
class PasswordGate {
  PasswordGate({
    this.maxFailures = 5,
    this.lockFor = const Duration(seconds: 60),
    this.grace = const Duration(minutes: 10),
    this.verifier,
    this.onStateChanged,
  });

  final int maxFailures;
  final Duration lockFor;
  final Duration grace;
  final Future<bool> Function(String)? verifier;
  final Future<void> Function(Map<String, Object?>)? onStateChanged;
  bool _unlocked = false;
  DateTime? _backgroundAt;

  void restore(Map<String, Object?> state) {
    failures = state['failures'] as int? ?? 0;
    final stamp = state['lockedUntil'] as int?;
    lockedUntil = stamp == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(stamp);
    lock();
  }

  Future<bool> verify(String password, {DateTime? now}) async {
    final moment = now ?? DateTime.now();
    if (lockedUntil != null && moment.isBefore(lockedUntil!)) return false;
    final valid = verifier == null
        ? password == defaultPassword
        : await verifier!(password);
    final success = _recordAttempt(valid, moment);
    try {
      await onStateChanged?.call({
        'failures': failures,
        'lockedUntil': lockedUntil?.millisecondsSinceEpoch,
      });
    } catch (_) {
      lock();
      rethrow;
    }
    return success;
  }

  static const defaultPassword = 'QWEasdZXC@2026';

  int failures = 0;
  DateTime? lockedUntil;
  DateTime? unlockedUntil;

  bool withinGraceAt(DateTime now) =>
      _unlocked &&
      (_backgroundAt == null || now.difference(_backgroundAt!) < grace);

  bool get withinGrace => withinGraceAt(DateTime.now());

  void backgrounded({DateTime? now}) {
    if (_unlocked) _backgroundAt ??= now ?? DateTime.now();
  }

  bool resumed({DateTime? now}) {
    final active = withinGraceAt(now ?? DateTime.now());
    if (!active) lock();
    _backgroundAt = null;
    return active;
  }

  int secondsLeft(DateTime now) {
    final until = lockedUntil;
    if (until == null || !now.isBefore(until)) return 0;
    final gap = until.difference(now);
    return gap.inSeconds + (gap.inMilliseconds % 1000 == 0 ? 0 : 1);
  }

  /// 校验明文。正确时清零错误并打开免输入窗口，错误时累计，达到上限开始锁定。
  bool submit(String password, {DateTime? now}) {
    final moment = now ?? DateTime.now();
    if (lockedUntil != null && moment.isBefore(lockedUntil!)) return false;
    if (verifier != null)
      throw StateError('Use asynchronous credential verification');
    return _recordAttempt(password == defaultPassword, moment);
  }

  bool _recordAttempt(bool valid, DateTime moment) {
    if (valid) {
      failures = 0;
      lockedUntil = null;
      unlockedUntil = null;
      _unlocked = true;
      _backgroundAt = null;
      return true;
    }
    failures += 1;
    if (failures >= maxFailures) {
      lockedUntil = moment.add(lockFor);
    }
    return false;
  }

  void lock() {
    unlockedUntil = null;
    _unlocked = false;
    _backgroundAt = null;
  }

  /// 仅用于本地调试预览。正常进入必须走 [submit]。
  void grant(bool unlocked) {
    if (unlocked) {
      unlockedUntil = null;
      _unlocked = true;
      _backgroundAt = null;
    }
  }
}

/// 门禁页。只有输入框、确认按钮和错误提示，不展示任何数据。
class PasswordGatePage extends StatelessWidget {
  const PasswordGatePage({
    super.key,
    required this.gate,
    required this.onUnlocked,
  });

  final PasswordGate gate;
  final VoidCallback onUnlocked;

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('password-gate'),
    backgroundColor: LingTheme.of(context).palette.pageBackground,
    body: PasswordGateForm(gate: gate, onUnlocked: onUnlocked),
  );
}

class PasswordGateForm extends StatefulWidget {
  const PasswordGateForm({
    super.key,
    required this.gate,
    required this.onUnlocked,
    this.contentPassword = false,
  });

  final PasswordGate gate;
  final VoidCallback onUnlocked;
  final bool contentPassword;

  @override
  State<PasswordGateForm> createState() => _PasswordGateFormState();
}

class _PasswordGateFormState extends State<PasswordGateForm> {
  final _controller = TextEditingController();
  var _wrong = false;
  var _submitting = false;
  String? _error;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_controller.text.isEmpty || _submitting) return;
    final locked =
        widget.gate.lockedUntil != null &&
        DateTime.now().isBefore(widget.gate.lockedUntil!);
    if (locked) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    bool ok;
    try {
      ok = await widget.gate.verify(_controller.text);
    } catch (_) {
      if (mounted)
        setState(() {
          _submitting = false;
          _error = '门禁校验失败，请检查连接后重试';
        });
      return;
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _wrong = true;
      _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final left = widget.gate.secondsLeft(DateTime.now());
    final prefix = widget.contentPassword ? 'visibility' : 'gate';
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final display = TextStyle(
      fontFamily: palette.displayFont,
      fontWeight: palette.displayWeight,
      color: palette.onSurface,
    );
    final submit = ValueListenableBuilder(
      valueListenable: _controller,
      builder: (context, input, _) => FilledButton(
        key: ValueKey('$prefix-submit'),
        onPressed: left == 0 && input.text.isNotEmpty && !_submitting
            ? _submit
            : null,
        child: Text(widget.contentPassword ? '确认' : '进入'),
      ),
    );
    return Center(
      child: SingleChildScrollView(
        padding: android
            ? const EdgeInsets.symmetric(vertical: 34, horizontal: 28)
            : EdgeInsets.all(palette.space(2)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: android ? 262 : 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null) Text(_error!),
              if (_submitting) const LinearProgressIndicator(),
              if (android) ...[
                ExcludeSemantics(
                  child: Container(
                    width: 62,
                    height: 62,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: palette.primary,
                      borderRadius: BorderRadius.circular(
                        palette.theme == core.Theme.COLOR_FIELD ? 0 : 18,
                      ),
                    ),
                    child: Text(
                      'LL',
                      style: display.copyWith(
                        fontSize: 28,
                        color: palette.onPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text('LingLing', style: display.copyWith(fontSize: 21)),
                const SizedBox(height: 22),
                Text(
                  widget.contentPassword ? '更改聊天记录可见性' : '请输入访问密码',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.onSurfaceVariant,
                  ),
                ),
              ] else if (widget.contentPassword)
                const Text('该设置仅在本机生效，更改需要内容密码。')
              else
                Text(
                  'LingLing',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              SizedBox(height: android ? 9 : 16),
              TextField(
                key: ValueKey('$prefix-password'),
                controller: _controller,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                enabled: left == 0,
                decoration: InputDecoration(
                  labelText: widget.contentPassword ? '内容密码' : '访问密码',
                ),
                onSubmitted: (_) => _submit(),
              ),
              if (_wrong && left == 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '密码错误',
                    key: ValueKey('$prefix-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: android ? 10.5 : null,
                    ),
                  ),
                ),
              if (left > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '已锁定，${left}s 后可重试',
                    key: ValueKey('$prefix-locked'),
                    style: TextStyle(color: palette.onSurfaceVariant),
                  ),
                ),
              if (android && _wrong && left == 0)
                Text(
                  '还可尝试 ${widget.gate.maxFailures - widget.gate.failures} 次',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              if (android && left > 0) ...[
                const SizedBox(height: 9),
                LinearProgressIndicator(
                  value: left / widget.gate.lockFor.inSeconds,
                ),
              ],
              SizedBox(height: android ? 9 : 12),
              if (android)
                SizedBox(width: double.infinity, child: submit)
              else
                submit,
            ],
          ),
        ),
      ),
    );
  }
}

/// 仅供测试确认哈希口径稳定。门禁本身比对明文，哈希留给后端下发盐值后使用。
String sha256Of(String text) => sha256.convert(utf8.encode(text)).toString();
