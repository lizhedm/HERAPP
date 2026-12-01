import 'settings/connection_settings.dart';
import 'storage/local_store.dart';

import 'package:flutter/foundation.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import 'theme/ling_theme.dart';
import 'timewall/time_wall_screen.dart';
import 'widgets/parts/ling_parts.dart';

const String kDefaultApiBase = String.fromEnvironment(
  'LING_API',
  defaultValue: kIsWeb ? 'http://127.0.0.1:8765' : '',
);
const String kDefaultToken = String.fromEnvironment(
  'LING_TOKEN',
  defaultValue: kIsWeb ? 'dev-local' : '',
);

void main() {
  const unlocked = bool.fromEnvironment('LING_UNLOCKED');
  runApp(LingApp(startUnlocked: unlocked && (kIsWeb || kDebugMode)));
}

/// 应用入口。时间墙从后端拉取日清单、评估结果与封面。
class LingApp extends StatefulWidget {
  const LingApp({
    super.key,
    this.baseUrl = kDefaultApiBase,
    this.token = kDefaultToken,
    this.theme = core.Theme.PAPER_CALENDAR,
    this.startUnlocked = false,
  });

  final String baseUrl;
  final String token;
  final core.Theme theme;
  final bool startUnlocked;

  @override
  State<LingApp> createState() => _LingAppState();
}

class _LingAppState extends State<LingApp> {
  late core.Theme _theme = widget.theme;
  ConnectionSettings? _connection;
  @override
  void initState() {
    super.initState();
    if (!kIsWeb && widget.baseUrl.isEmpty && widget.token.isEmpty)
      _restoreConnection();
  }

  Future<void> _restoreConnection() async {
    try {
      final saved = await ConnectionSettings.load(const DeviceStorage());
      if (mounted && _connection == null) setState(() => _connection = saved);
    } catch (_) {
      /* A missing or unreadable configuration stays on the configuration page. */
    }
  }

  Future<void> _configure(BuildContext context) => showLingDialog<void>(
    context: context,
    builder: (dialog) => LingStyledDialog(
      title: const Text('配置后端'),
      content: ConnectionEditor(
        storage: const DeviceStorage(),
        initial: _connection,
        onSaved: (config) {
          Navigator.of(dialog).pop();
          setState(() => _connection = config);
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: const Text('取消'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final config =
        _connection ?? ConnectionSettings(widget.baseUrl, widget.token);
    final baseUrl = config.baseUrl;
    final token = config.token;
    final hasConfig = config.valid;
    return MaterialApp(
      title: 'LingLing',
      debugShowCheckedModeBanner: false,
      theme: lingThemeData(_theme),
      builder: (context, child) =>
          LingWallpaper(child: LingKeyboardDismiss(child: child!)),
      home: Builder(
        builder: (context) => hasConfig
            ? TimeWallScreen(
                key: ValueKey(storageKey('$baseUrl\n$token')),
                onConfigure: () => _configure(context),
                baseUrl: baseUrl,
                token: token,
                theme: widget.theme,
                startUnlocked: widget.startUnlocked,
                onThemeChanged: (theme) {
                  if (_theme != theme) setState(() => _theme = theme);
                },
              )
            : _PendingConfigPage(onConfigure: () => _configure(context)),
      ),
    );
  }
}

class _PendingConfigPage extends StatelessWidget {
  const _PendingConfigPage({required this.onConfigure});
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        child: LingSyncStateView(
          status: core.SyncStatus.PENDING_CONFIG,
          onOpenConfig: onConfigure,
        ),
      ),
    ),
  );
}
