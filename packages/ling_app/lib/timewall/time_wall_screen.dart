import 'dart:async';

import 'package:flutter/foundation.dart';

import '../storage/local_store.dart';
import '../gate/device_credentials.dart';

import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/ling_client.dart';
import '../edit/day_user_data.dart';
import '../gate/password_gate.dart';
import '../memory/anniversary_repository.dart';
import '../settings/display_preferences.dart';
import '../settings/settings_page.dart';
import '../settings/visibility.dart';
import '../shell/app_shell.dart';
import '../widgets/parts/ling_parts.dart';
import 'time_wall.dart';
import 'time_wall_data.dart';
import 'time_wall_loader.dart';

/// 从后端拉取时间墙数据并展示。
///
/// 地址与令牌由调用方传入。设置页尚未完成，入口暂用本机默认值。
class TimeWallScreen extends StatefulWidget {
  const TimeWallScreen({
    super.key,
    required this.baseUrl,
    required this.token,
    this.theme = core.Theme.PAPER_CALENDAR,
    this.startUnlocked = false,
    this.onThemeChanged,
    this.onConfigure,
    LingClient? client,
  }) : _client = client;

  final String baseUrl;
  final String token;
  final core.Theme theme;
  final bool startUnlocked;
  final ValueChanged<core.Theme>? onThemeChanged;
  final VoidCallback? onConfigure;
  final LingClient? _client;

  @override
  State<TimeWallScreen> createState() => _TimeWallScreenState();
}

class _TimeWallScreenState extends State<TimeWallScreen>
    with WidgetsBindingObserver {
  late final LingClient _client =
      widget._client ??
      LingClient(
        baseUrl: widget.baseUrl,
        token: widget.token,
        storage: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? const DeviceStorage()
            : null,
      );
  late final TimeWallLoader _loader = TimeWallLoader(_client);
  late final DayUserDataStore _userData = DayUserDataStore(_client);
  late final AnniversaryRepository _anniversaryRepository =
      AnniversaryRepository(_client);
  List<core.Anniversary> _anniversaries = const [];
  late PasswordGate _gate = PasswordGate()..grant(widget.startUnlocked);
  DeviceCredentials? _credentials;
  bool _initialized = false;
  Object? _initializationError;
  int _conflicts = 0;
  int _syncGeneration = 0;
  StreamSubscription<dynamic>? _network;
  SharedPreferences? _storage;
  DisplayPreferences? _display;
  ContentVisibility? _visibility;

  List<DayRecord>? _days;
  core.SyncStatus _sync = core.SyncStatus.IDLE;
  DateTime? _lastSync;
  late core.Theme _theme = widget.theme;
  final _shellKey = GlobalKey<AppShellState>();
  final _wallKey = GlobalKey<TimeWallState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _client.addListener(_clientChanged);
    _initialize();
  }

  @override
  void dispose() {
    _network?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _client.removeListener(_clientChanged);
    if (widget._client == null) _client.close();
    _display?.dispose();
    _visibility?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _gate.backgrounded();
    }
    if (state == AppLifecycleState.resumed && _initialized) {
      if (!_gate.resumed()) _client.clearGateSession();
      unawaited(_client.flushPending());
      setState(() {});
    }
  }

  void _lockGate() {
    _gate.lock();
    _client.clearGateSession();
    setState(() {});
  }

  void _clientChanged() {
    if (!mounted) return;
    setState(() {});
    if (_client.conflictCount > _conflicts) {
      _conflicts = _client.conflictCount;
      _applyRemoteEdits();
    }
  }

  Future<void> _applyRemoteEdits() async {
    final local = await _client.localUserData();
    for (final record in local.records) {
      if (record.entity == 'DAY_CARD_USER_DATA')
        _userData.byDate[record.key] = DayUserData.fromPayload(
          record.payload,
          record.updatedAt,
        );
    }
    if (!mounted) return;
    setState(() {
      _anniversaries = AnniversaryRepository.fromPage(local);
      _days = _days?.map(_userData.apply).toList();
      _syncGeneration++;
    });
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(const SnackBar(content: Text('其他设备已有更新，已使用最新记录')));
  }

  Future<void> _initialize() async {
    _initializationError = null;
    if (_client.storage != null) {
      try {
        _credentials = DeviceCredentials(_client);
        await _credentials!.initialize();
        _gate = _credentials!.gate..grant(widget.startUnlocked);
        await _client.localUserData();
        _network ??= DeviceStorage.connectivity.receiveBroadcastStream().listen(
          (online) {
            _client.offline = online != true;
            if (online == true && mounted && _initialized) unawaited(_load());
          },
          onError: (Object _) {},
        );
      } catch (error) {
        if (mounted) setState(() => _initializationError = error);
        return;
      }
    } else {
      _gate = PasswordGate(
        verifier: (password) async {
          try {
            await _client.openGateSession(password);
            return true;
          } on ApiException catch (error) {
            if (error.unauthorized) return false;
            rethrow;
          }
        },
      )..grant(widget.startUnlocked);
    }
    SharedPreferences? storage;
    try {
      storage = await SharedPreferences.getInstance();
    } catch (_) {
      // 浏览器禁用站点存储时仍可在当前会话中调整偏好。
    }
    if (!mounted) return;
    setState(() {
      _initialized = true;
      _storage = storage;
      _theme =
          core.enumByName(
            core.Theme.values,
            storage?.getString('display.theme'),
          ) ??
          widget.theme;
      _display = DisplayPreferences(storage);
      _visibility = ContentVisibility(
        gate: _credentials?.content,
        hidden: storage?.getBool('display.contentHidden') ?? false,
        onChanged: (hidden) =>
            storage?.setBool('display.contentHidden', hidden),
      );
    });
    widget.onThemeChanged?.call(_theme);
    await _load();
  }

  void _setTheme(core.Theme theme) {
    setState(() => _theme = theme);
    _storage?.setString('display.theme', theme.name);
    widget.onThemeChanged?.call(theme);
  }

  Future<void> _load({Set<String>? dates}) async {
    if (_sync == core.SyncStatus.SYNCING) return;
    var previewPublished = false;
    setState(() => _sync = core.SyncStatus.SYNCING);
    try {
      _client.usingCache = false;
      await _client.flushPending();
      await _credentials?.refresh();
      final loaded = await _loader.load(
        dates: dates,
        onMetadata: dates == null && _days == null
            ? (records) {
                if (!mounted) return;
                previewPublished = true;
                setState(() => _days = records);
              }
            : null,
      );
      List<core.Anniversary>? anniversaries;
      try {
        if (dates == null) await _userData.load();
      } on ApiException {
        // 用户编辑拉取失败时先展示评估数据，编辑时再回写。
      }
      if (dates == null) {
        try {
          anniversaries = await _anniversaryRepository.load();
        } on ApiException {
          // 纪念日拉取失败时保留已显示的本地列表。
        }
      }
      if (!mounted) return;
      setState(() {
        if (anniversaries != null) _anniversaries = anniversaries;
        final records = {
          if (dates != null)
            for (final day in _days ?? const <DayRecord>[])
              if (!dates.contains(day.date)) day.date: day,
          for (final day in loaded) day.date: _userData.apply(day),
        };
        _days = records.values.toList()
          ..sort((a, b) => a.date.compareTo(b.date));
        _syncGeneration++;
        _lastSync = DateTime.now();
        _sync = _loader.failedDays.isEmpty
            ? core.SyncStatus.SUCCESS
            : core.SyncStatus.PARTIAL_SUCCESS;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (error is ApiException && error.unauthorized && previewPublished) {
          _days = null;
        }
        _sync = error is ApiException && error.unauthorized
            ? core.SyncStatus.AUTH_FAILED
            : core.SyncStatus.FAILED;
      });
    }
  }

  Future<void> _syncDay(String date) async {
    await _load(dates: {date});
    if (_loader.failedDays.containsKey(date) ||
        !(_days?.any((day) => day.date == date && day.synced) ?? false)) {
      throw StateError('单日同步未完成');
    }
  }

  void _openWall(VoidCallback open) {
    _shellKey.currentState?.showWall();
    WidgetsBinding.instance.addPostFrameCallback((_) => open());
  }

  Future<void> _saveDay(DayRecord day) async {
    setState(() {
      _days = [
        for (final current in _days!) current.date == day.date ? day : current,
        if (!_days!.any((current) => current.date == day.date)) day,
      ];
    });
    try {
      await _userData.save(day);
    } on ApiException {
      // 回写失败保留本地结果，下次进入时以服务端为准。
    }
  }

  Future<core.Anniversary> _saveAnniversary(core.Anniversary item) async {
    final saved = await _anniversaryRepository.save(item);
    if (mounted)
      setState(() {
        _anniversaries = [
          for (final current in _anniversaries)
            if (current.id != saved.id) current,
          saved,
        ];
      });
    return saved;
  }

  Future<void> _deleteAnniversary(core.Anniversary item) async {
    await _anniversaryRepository.delete(item);
    if (mounted)
      setState(
        () => _anniversaries = [
          for (final current in _anniversaries)
            if (current.id != item.id) current,
        ],
      );
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return Scaffold(
        body: Center(
          child: _initializationError == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('无法读取本机数据，请重试'),
                    TextButton(onPressed: _initialize, child: const Text('重试')),
                  ],
                ),
        ),
      );
    }
    if (_credentials?.hasGateCredential == false) {
      final loading = _sync == core.SyncStatus.SYNCING;
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (loading) const CircularProgressIndicator(),
                  Text(
                    loading ? '正在获取访问凭据…' : '未能取得访问凭据',
                    textAlign: TextAlign.center,
                  ),
                  if (!loading)
                    FilledButton(onPressed: _load, child: const Text('重试')),
                  if (widget.onConfigure != null)
                    TextButton(
                      onPressed: widget.onConfigure,
                      child: const Text('配置后端'),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (!_gate.withinGrace) {
      return PasswordGatePage(gate: _gate, onUnlocked: () => setState(() {}));
    }
    final days = _days;
    final visibility = _visibility;
    if (days != null && visibility != null) {
      return ListenableBuilder(
        listenable: visibility,
        builder: (context, _) => AppShell(
          key: _shellKey,
          days: days,
          anniversaries: _anniversaries,
          onSaveAnniversary: _saveAnniversary,
          onDeleteAnniversary: _deleteAnniversary,
          theme: _theme,
          client: _client,
          gate: _gate,
          visibility: visibility,
          contentHidden: visibility.hidden,
          displayPreferences: _display,
          onLock: _lockGate,
          onDayChanged: _saveDay,
          onSyncDay: _syncDay,
          syncGeneration: _syncGeneration,
          today: _loader.today,
          wallKey: _wallKey,
          onOpenWeek: (monday) =>
              _openWall(() => _wallKey.currentState?.openWeek(monday)),
          onOpenMonth: (month) =>
              _openWall(() => _wallKey.currentState?.openMonth(month)),
          settings: SettingsPage(
            onConfigure: widget.onConfigure,
            onCheckRelease: _client.storage == null ? null : _client.appRelease,
            pendingWrites: _client.pendingCount,
            usingCache: _client.usingCache,
            onRetryWrites: () => _client.flushPending(),
            theme: _theme,
            syncedDays: days.length,
            onTheme: _setTheme,
            preferences: _display,
            visibility: visibility,
            onLock: _lockGate,
            syncStatus: _sync,
            lastSync: _lastSync,
            onSync: _load,
            onRetryDates: (dates) => _load(dates: dates),
            coverVersion: _loader.coverVersion,
            promptVersion: _loader.promptVersion,
            failedDates: [
              for (final failure in _loader.failedDays.entries)
                LingFailedDate(date: failure.key, reason: failure.value),
            ],
          ),
        ),
      );
    }
    if (_sync == core.SyncStatus.FAILED ||
        _sync == core.SyncStatus.AUTH_FAILED) {
      return LingSyncStateView(
        status: _sync,
        onRetry: _sync == core.SyncStatus.AUTH_FAILED ? null : _load,
      );
    }
    return const Center(
      child: CircularProgressIndicator(key: ValueKey('timewall-loading')),
    );
  }
}
