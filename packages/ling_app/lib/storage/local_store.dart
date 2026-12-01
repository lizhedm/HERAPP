import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

abstract interface class LocalStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

/// Android stores each document atomically, encrypted with a Keystore key.
class DeviceStorage implements LocalStorage {
  const DeviceStorage();
  static const channel = MethodChannel('app.lingling/device');
  static const connectivity = EventChannel('app.lingling/connectivity');
  @override
  Future<String?> read(String key) =>
      channel.invokeMethod<String>('read', {'key': key});
  @override
  Future<void> write(String key, String value) =>
      channel.invokeMethod<void>('write', {'key': key, 'value': value});
}

String storageKey(String value) =>
    sha256.convert(utf8.encode(value)).toString();

/// Serial transactions prevent an acknowledgement from erasing a newer edit.
class LocalDocument {
  LocalDocument(this.storage, this.key);
  final LocalStorage storage;
  final String key;
  Future<void> _tail = Future.value();
  Map<String, dynamic>? _value;

  Future<Map<String, dynamic>> read() async {
    await _tail;
    if (_value == null) {
      final encoded = await storage.read(key);
      _value = encoded == null
          ? {}
          : jsonDecode(encoded) as Map<String, dynamic>;
    }
    return jsonDecode(jsonEncode(_value)) as Map<String, dynamic>;
  }

  Future<void> update(void Function(Map<String, dynamic>) change) {
    final previous = _tail;
    final next = () async {
      await previous;
      if (_value == null) {
        final encoded = await storage.read(key);
        _value = encoded == null
            ? {}
            : jsonDecode(encoded) as Map<String, dynamic>;
      }
      final draft = jsonDecode(jsonEncode(_value)) as Map<String, dynamic>;
      change(draft);
      await storage.write(key, jsonEncode(draft));
      _value = draft;
    }();
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }
}
