import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../storage/local_store.dart';

class ConnectionSettings {
  ConnectionSettings(String url, String accessToken)
    : baseUrl = url.trim().replaceFirst(RegExp(r'/+$'), ''),
      token = accessToken.trim();
  final String baseUrl;
  final String token;
  bool get valid {
    final uri = Uri.tryParse(baseUrl);
    return token.isNotEmpty &&
        uri != null &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment &&
        (uri.scheme == 'https' ||
            (uri.scheme == 'http' && (kIsWeb || kDebugMode)));
  }

  Future<void> save(LocalStorage storage) => storage.write(
    'connection',
    jsonEncode({'baseUrl': baseUrl, 'token': token}),
  );
  static Future<ConnectionSettings?> load(LocalStorage storage) async {
    final value = await storage.read('connection');
    if (value == null) return null;
    final json = jsonDecode(value) as Map;
    final settings = ConnectionSettings(
      json['baseUrl'] as String,
      json['token'] as String,
    );
    return settings.valid ? settings : null;
  }
}

class ConnectionEditor extends StatefulWidget {
  const ConnectionEditor({
    super.key,
    required this.storage,
    required this.onSaved,
    this.initial,
  });
  final LocalStorage storage;
  final ValueChanged<ConnectionSettings> onSaved;
  final ConnectionSettings? initial;
  @override
  State<ConnectionEditor> createState() => _ConnectionEditorState();
}

class _ConnectionEditorState extends State<ConnectionEditor> {
  late final _url = TextEditingController(text: widget.initial?.baseUrl);
  late final _token = TextEditingController(text: widget.initial?.token);
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final config = ConnectionSettings(_url.text, _token.text);
    if (!config.valid) {
      setState(() => _error = '请输入有效的 HTTPS 后端地址和访问令牌');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await config.save(widget.storage);
      if (mounted) widget.onSaved(config);
    } catch (_) {
      if (mounted) setState(() => _error = '无法保存配置，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const ValueKey('connection-url'),
          controller: _url,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: '后端地址',
            hintText: 'https://example.com',
          ),
        ),
        TextField(
          key: const ValueKey('connection-token'),
          controller: _token,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          decoration: const InputDecoration(labelText: '访问令牌'),
        ),
        const SizedBox(height: 16),
        const Text('配置仅保存在本机。切换后端后会重新同步数据。'),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? '正在保存…' : '保存配置'),
        ),
      ],
    ),
  );
}
