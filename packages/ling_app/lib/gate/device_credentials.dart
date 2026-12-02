import 'package:flutter/foundation.dart';

import '../api/ling_client.dart';
import '../storage/local_store.dart';
import 'password_gate.dart';

/// Independent gate/content credentials and lock state, encrypted on Android.
class DeviceCredentials {
  DeviceCredentials(
    this.client, {
    bool allowDevelopmentCredentials = kDebugMode,
  }) : _hashes = allowDevelopmentCredentials ? {..._developmentHashes} : {},
       document = LocalDocument(
         client.storage!,
         'auth-${storageKey('${client.baseUrl}\n${client.token}')}',
       );
  final LingClient client;
  final LocalDocument document;
  static const _scopes = ['gate', 'gate_ta', 'content'];
  static const _developmentHashes = <String, String>{
    'gate': r'$argon2id$v=19$m=65536,t=3,p=1$bGluZy1nYXRlLTAwMDAwMQ$nK548SHSDFdeCQKxTI6HMmoBEz3TkFS6MKjyHAh6QQ4',
    'content': r'$argon2id$v=19$m=65536,t=3,p=1$bGluZy1jb250ZW50LXYxIQ$9TJeIjPkrfsn10xW85OglsPciNiI6evVTDb00HcXCLA',
  };
  final Map<String, String> _hashes;
  bool get hasGateCredential => _hashes.containsKey('gate');
  late final PasswordGate gate;
  late final PasswordGate content;

  Future<void> initialize() async {
    final state = await document.read();
    for (final scope in _scopes) {
      final hash = state['$scope.hash'] as String?;
      if (hash != null) _hashes[scope] = hash;
    }
    PasswordGate create(String scope, Duration grace) => PasswordGate(
      grace: grace,
      verifier: (password) async {
        if (_hashes[scope] == null) {
          throw StateError('Credential not provisioned');
        }
        if (scope == 'gate') {
          try {
            await client.openGateSession(password);
            return true;
          } on ApiException catch (error) {
            if (error.unauthorized) return false;
            rethrow;
          }
        }
        return await DeviceStorage.channel.invokeMethod<bool>(
              'verifyCredential',
              {'password': password, 'hash': _hashes[scope]!},
            ) ??
            false;
      },
      onStateChanged: (value) =>
          document.update((state) => state['$scope.state'] = value),
    )..restore((state['$scope.state'] as Map?)?.cast<String, Object?>() ?? {});
    gate = create('gate', const Duration(minutes: 10));
    content = create('content', Duration.zero);
  }

  Future<void> refresh() async {
    Future<MapEntry<String, String>?> fetch(String scope) async {
      Map<String, Object?> credential;
      try {
        credential = await client.credential(scope);
      } on ApiException catch (error) {
        if (scope == 'gate_ta' && error.statusCode == 404) return null;
        rethrow;
      }
      final hash = credential['passwordHash'] as String? ?? '';
      if (hash.isEmpty) return null;
      if (credential['algo'] != 'argon2id' ||
          !RegExp(
            r'^\$argon2id\$v=19\$m=65536,t=3,p=1\$[A-Za-z0-9+/]{22}\$[A-Za-z0-9+/]{43}$',
          ).hasMatch(hash)) {
        throw const FormatException('Unsupported credential');
      }
      return MapEntry(scope, hash);
    }

    final entries = await Future.wait(_scopes.map(fetch));
    final replacements = {
      for (final entry in entries)
        if (entry != null) entry.key: entry.value,
    };
    await document.update((state) {
      for (final entry in replacements.entries) {
        state['${entry.key}.hash'] = entry.value;
      }
    });
    _hashes.addAll(replacements);
  }
}
