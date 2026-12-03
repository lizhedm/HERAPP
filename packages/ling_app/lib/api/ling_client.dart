import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:flutter/foundation.dart';

import '../storage/local_store.dart';

import 'package:http/http.dart' as http;

/// 后端返回的错误。401 表示令牌无效，其余按 HTTP 状态区分。
class ApiException implements Exception {
  ApiException(this.statusCode, this.body);
  final int statusCode;
  final String body;

  bool get unauthorized => statusCode == 401;

  @override
  String toString() => 'ApiException($statusCode)';
}

/// 日清单里的一天。etag 是日文件内容哈希，客户端据此决定要不要重拉。
class ManifestDay {
  const ManifestDay({
    required this.date,
    required this.etag,
    required this.messageCount,
    this.interaction = const {},
  });

  final String date;
  final String etag;
  final int messageCount;
  final Map<String, num> interaction;

  factory ManifestDay.fromJson(Map<String, Object?> json) => ManifestDay(
    date: json['date'] as String,
    etag: json['etag'] as String,
    messageCount: json['messageCount'] as int,
    interaction: {
      for (final entry in (json['interaction'] as Map? ?? {}).entries)
        if (entry.value is num) entry.key.toString(): entry.value as num,
    },
  );
}

class Manifest {
  const Manifest({required this.today, required this.days});

  final String today;
  final List<ManifestDay> days;

  factory Manifest.fromJson(Map<String, Object?> json) => Manifest(
    today: json['today'] as String,
    days: [
      for (final day in json['days'] as List<Object?>)
        ManifestDay.fromJson(day as Map<String, Object?>),
    ],
  );
}

/// 一天的评估结果。没有记录的日期不出现在列表里，客户端按待评估处理。
class EvaluationDto {
  const EvaluationDto({
    required this.date,
    required this.status,
    this.overallScore,
    this.emotionType,
    this.emotionScore,
    this.intimacyScore,
    this.summary,
    this.promptVersion,
    this.highlights = const [],
    this.funMoments = const [],
    this.observations = const {},
  });

  final String date;
  final String status;
  final int? overallScore;
  final String? emotionType;
  final int? emotionScore;
  final int? intimacyScore;
  final String? summary;
  final String? promptVersion;
  final List<String> highlights;
  final List<String> funMoments;
  final Map<String, List<String>> observations;

  factory EvaluationDto.fromJson(Map<String, Object?> json) => EvaluationDto(
    date: json['date'] as String,
    status: json['status'] as String,
    overallScore: json['overallScore'] as int?,
    emotionType: json['emotionType'] as String?,
    emotionScore: json['emotionScore'] as int?,
    intimacyScore: json['intimacyScore'] as int?,
    summary: json['summary'] as String?,
    promptVersion: json['promptVersion'] as String?,
    highlights: [
      for (final item in json['highlights'] as List<Object?>? ?? const [])
        item.toString(),
    ],
    funMoments: [
      for (final item in json['funMoments'] as List<Object?>? ?? const [])
        item.toString(),
    ],
    observations: {
      for (final entry in (json['observations'] as Map? ?? {}).entries)
        entry.key.toString(): [
          for (final item in (entry.value as List? ?? [])) item.toString(),
        ],
    },
  );
}

/// 一个日期的封面分配。contentHash 不变时字节不变，可按哈希缓存。
class CoverAssignment {
  const CoverAssignment({
    required this.date,
    required this.coverId,
    required this.contentHash,
  });

  final String date;
  final String coverId;
  final String contentHash;

  factory CoverAssignment.fromJson(Map<String, Object?> json) =>
      CoverAssignment(
        date: json['date'] as String,
        coverId: json['coverId'] as String,
        contentHash: json['contentHash'] as String,
      );
}

/// 日文件里一条消息的最小视图，只保留互动统计要用的字段。
class DayMessageDto {
  const DayMessageDto({
    required this.id,
    required this.senderId,
    required this.timestamp,
    required this.type,
    required this.content,
  });

  final String id;
  final String senderId;
  final String timestamp;
  final String type;
  final String content;
}

class DayFileDto {
  const DayFileDto({required this.messages, this.fileHash});

  final List<DayMessageDto> messages;
  final String? fileHash;

  factory DayFileDto.fromJson(Map<String, Object?> json) => DayFileDto(
    fileHash: json['fileHash'] as String?,
    messages: [
      for (final raw in json['messages'] as List<Object?>)
        DayMessageDto(
          id: (raw as Map<String, Object?>)['id'] as String? ?? '',
          senderId: raw['senderId'] as String? ?? '',
          timestamp: switch (raw['timestamp']) {
            int milliseconds => DateTime.fromMillisecondsSinceEpoch(
              milliseconds,
              isUtc: true,
            ).toIso8601String(),
            String timestamp => timestamp,
            _ => '',
          },
          type: raw['type'] as String? ?? 'OTHER',
          content: raw['content'] as String? ?? '',
        ),
    ],
  );
}

/// LingLing 后端的 HTTP 客户端。地址与令牌由设置页保存，本期先由入口传入。
class LingClient extends ChangeNotifier {
  LingClient({
    required this.baseUrl,
    required this.token,
    http.Client? httpClient,
    this.storage,
    this.autoRetry = true,
    this.requestTimeout = const Duration(seconds: 20),
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final String token;
  final http.Client _http;
  final LocalStorage? storage;
  final bool autoRetry;
  final Duration requestTimeout;
  late final _scope = storageKey('$baseUrl\n$token');
  late final _meJournal = LocalDocument(storage!, 'journal-$_scope');
  late final _taJournal = LocalDocument(storage!, 'journal-$_scope-ta');
  LocalDocument get _journal => perspective == 'ta' ? _taJournal : _meJournal;
  String perspective = 'me';
  String? _gateSession;
  String _remoteImageItemId(String itemId) =>
      perspective == 'ta' ? 'ta:$itemId' : itemId;
  int pendingCount = 0;
  int conflictCount = 0;
  bool usingCache = false;
  bool offline = false;
  bool authenticationFailed = false;
  bool _closed = false;
  int _attempts = 0;
  Timer? _retry;
  Future<void>? _flushing;

  String _cacheKey(String path) =>
      'cache-${storageKey('$_scope${path == '/v1/userdata' ? perspective : ''}$path')}';

  Future<http.Response> _fetch(String path) async {
    final key = _cacheKey(path);
    try {
      if (offline) throw http.ClientException('offline');
      final response = await _http
          .get(_uri(path), headers: _headers)
          .timeout(requestTimeout);
      if (response.statusCode != 200)
        throw ApiException(response.statusCode, response.body);
      if (storage != null)
        await storage!.write(key, base64Encode(response.bodyBytes));
      return response;
    } catch (error) {
      if (error is ApiException && error.statusCode < 500) rethrow;
      if (error is! ApiException &&
          error is! http.ClientException &&
          error is! TimeoutException)
        rethrow;
      final cached = await storage?.read(key);
      if (cached == null) rethrow;
      usingCache = true;
      return http.Response.bytes(base64Decode(cached), 200);
    }
  }

  void _changed() {
    if (!_closed) notifyListeners();
  }

  Future<void> _updatePendingCount() async {
    final state = await _journal.read();
    pendingCount =
        (state['pending'] as Map? ?? {}).length +
        (state['images'] as Map? ?? {}).length;
    _changed();
  }

  Future<UserDataPage> localUserData() async {
    if (storage == null) return const UserDataPage([]);
    final state = await _journal.read();
    pendingCount =
        (state['pending'] as Map? ?? {}).length +
        (state['images'] as Map? ?? {}).length;
    final records = <String, dynamic>{
      ...state['records'] as Map<String, dynamic>? ?? {},
      ...state['pending'] as Map<String, dynamic>? ?? {},
    };
    for (final id in (state['images'] as Map? ?? {}).keys) {
      if (records[id] != null && (state['images'] as Map)[id]['remove'] == null)
        records[id]['payload'] = {
          ...records[id]['payload'] as Map,
          'imagePending': true,
        };
    }
    return UserDataPage([
      for (final raw in records.values) UserDataRecord.fromJson(raw as Map),
    ]);
  }

  Future<void> queueImage(String entity, String itemId, Uint8List bytes) async {
    if (storage == null)
      throw StateError('Persistent storage is required for images');
    if (bytes.isEmpty || bytes.length > 2 * 1024 * 1024)
      throw const FormatException('Image too large');
    await _journal.update((state) {
      final images =
          state.putIfAbsent('images', () => <String, dynamic>{}) as Map;
      images['$entity:$itemId'] = {
        'entity': entity,
        'itemId': itemId,
        'hash': sha256.convert(bytes).toString(),
        'bytes': base64Encode(bytes),
      };
    });
    await _updatePendingCount();
  }

  Future<void> queueImageRemoval(
    String entity,
    String itemId,
    String? imageId,
  ) async {
    if (storage == null) return;
    await _journal.update((state) {
      final images =
          state.putIfAbsent('images', () => <String, dynamic>{}) as Map;
      final id = '$entity:$itemId';
      images.remove(id);
      if (imageId != null)
        images[id] = {
          'entity': entity,
          'itemId': itemId,
          'remove': imageId,
          'hash': 'remove:$imageId:${DateTime.now().microsecondsSinceEpoch}',
        };
    });
    await _updatePendingCount();
  }

  Future<Uint8List?> itemImageBytes(
    String entity,
    String itemId,
    String? imageId,
  ) async {
    if (storage != null) {
      final images = (await _journal.read())['images'] as Map? ?? {};
      final image = images['$entity:$itemId'] as Map?;
      if (image != null)
        return image['remove'] != null
            ? null
            : base64Decode(image['bytes'] as String);
    }
    if (imageId == null) return null;
    return (await _fetch(
      '/v1/images/${Uri.encodeComponent(imageId)}?variant=thumb',
    )).bodyBytes;
  }

  Future<void> _flushImages() async {
    final snapshot = ((await _journal.read())['images'] as Map? ?? {});
    for (final entry in snapshot.entries) {
      final image = entry.value as Map;
      try {
        if (image['remove'] != null) {
          final response = await _http
              .delete(
                _uri(
                  '/v1/images/${Uri.encodeComponent(image['remove'] as String)}/refs/${Uri.encodeComponent(_remoteImageItemId(image['itemId'] as String))}',
                ),
                headers: _headers,
              )
              .timeout(requestTimeout);
          if (response.statusCode != 200 && response.statusCode != 404)
            throw ApiException(response.statusCode, response.body);
          await _journal.update((state) {
            final images = state['images'] as Map;
            if (images[entry.key]?['hash'] == image['hash'])
              images.remove(entry.key);
          });
          continue;
        }
        final request = http.MultipartRequest('POST', _uri('/v1/images'))
          ..headers.addAll(_headers)
          ..fields.addAll({
            'itemId': _remoteImageItemId(image['itemId'] as String),
            'idempotencyKey':
                '${_remoteImageItemId(image['itemId'] as String)}:${image['hash']}',
          })
          ..files.add(
            http.MultipartFile.fromBytes(
              'file',
              base64Decode(image['bytes'] as String),
              filename: 'image.jpg',
            ),
          );
        final stream = await _http.send(request).timeout(requestTimeout);
        final response = await http.Response.fromStream(stream)
            .timeout(requestTimeout);
        if (response.statusCode != 200)
          throw ApiException(response.statusCode, response.body);
        final imageId =
            (jsonDecode(utf8.decode(response.bodyBytes)) as Map)['imageId']
                as String;
        await _journal.update((state) {
          final images = state['images'] as Map;
          if (images[entry.key]?['hash'] != image['hash']) return;
          final pending =
              state.putIfAbsent('pending', () => <String, dynamic>{}) as Map;
          final record =
              (pending[entry.key] ?? (state['records'] as Map?)?[entry.key])
                  as Map?;
          if (record == null) return;
          final stamp = record['updatedAt'] as int;
          pending[entry.key] = {
            ...record,
            'updatedAt': stamp + 1,
            'payload': {
              ...record['payload'] as Map,
              'imageId': imageId,
              'hasImage': true,
            },
          };
          images.remove(entry.key);
        });
      } on ApiException catch (error) {
        authenticationFailed = error.unauthorized;
      } on http.ClientException {
        /* Remain in the encrypted journal. */
      } on TimeoutException {
        /* Retry alongside the next metadata flush. */
      } on FormatException {
        /* Invalid responses never acknowledge an upload. */
      } on TypeError {
        /* Invalid response shape. */
      }
    }
  }

  Future<void> queueUserData(List<Map<String, Object?>> changes) async {
    if (storage == null) throw StateError('Persistent storage is required');
    await _journal.update((state) {
      final pending =
          state.putIfAbsent('pending', () => <String, dynamic>{}) as Map;
      final records =
          state.putIfAbsent('records', () => <String, dynamic>{}) as Map;
      for (final change in changes) {
        final id = '${change['entity']}:${change['entityKey']}';
        if ((change['payload'] as Map)['deleted'] == true)
          (state['images'] as Map?)?.remove(id);
        final prior = (pending[id] ?? records[id]) as Map?;
        final stamp = change['updatedAt'] as int;
        final previousStamp = prior?['updatedAt'] as int? ?? -1;
        pending[id] = {
          ...change,
          'updatedAt': stamp > previousStamp ? stamp : previousStamp + 1,
        };
      }
    });
    await _updatePendingCount();
  }

  Future<void> flushPending({bool manual = true}) {
    if (storage == null || _closed) return Future.value();
    if (_flushing != null) return _flushing!;
    if (manual) _attempts = 0;
    _retry?.cancel();
    final result = _flush();
    _flushing = result;
    return result.whenComplete(() {
      _flushing = null;
    });
  }

  Future<void> _flush() async {
    if (offline) {
      await _updatePendingCount();
      return;
    }
    authenticationFailed = false;
    await _flushImages();
    final state = await _journal.read();
    final pending = state['pending'] as Map? ?? {};
    if (pending.isNotEmpty)
      try {
        final response = await _http
            .post(
              _uri('/v1/userdata'),
              headers: {..._headers, 'Content-Type': 'application/json'},
              body: jsonEncode(pending.values.toList()),
            )
            .timeout(requestTimeout);
        if (response.statusCode != 200)
          throw ApiException(response.statusCode, response.body);
        final results =
            (jsonDecode(utf8.decode(response.bodyBytes)) as Map)['results']
                as List;
        var conflicts = 0;
        await _journal.update((current) {
          final queued = current['pending'] as Map;
          final records =
              current.putIfAbsent('records', () => <String, dynamic>{}) as Map;
          for (final raw in results) {
            final result = raw as Map;
            if (result['verdict'] != 'ACCEPTED' && result['verdict'] != 'STALE')
              continue;
            final id = '${result['entity']}:${result['entityKey']}';
            if (!pending.containsKey(id)) continue;
            final record = result['record'] as Map;
            if (record['entity'] != result['entity'] ||
                record['entityKey'] != result['entityKey'])
              continue;
            records[id] = record;
            if ((queued[id] as Map?)?['updatedAt'] ==
                (pending[id] as Map)['updatedAt']) {
              queued.remove(id);
              if (result['verdict'] == 'STALE') conflicts++;
            }
          }
        });
        conflictCount += conflicts;
      } on ApiException catch (error) {
        authenticationFailed = error.unauthorized;
        // Leave unacknowledged changes in the journal.
      } on http.ClientException {
        // Leave unacknowledged changes in the journal.
      } on TimeoutException {
        // Leave unacknowledged changes in the journal.
      } on FormatException {
        // Leave unacknowledged changes in the journal.
      } on TypeError {
        // Leave unacknowledged changes in the journal.
      }
    await _updatePendingCount();
    if (pendingCount > 0) {
      _attempts++;
    } else {
      _attempts = 0;
    }
    if (pendingCount > 0 &&
        autoRetry &&
        !_closed &&
        !authenticationFailed &&
        _attempts < 5) {
      final seconds = 1 << (_attempts.clamp(1, 5));
      _retry = Timer(Duration(seconds: seconds), () {
        unawaited(flushPending(manual: false));
      });
    }
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $token',
    if (_gateSession != null) 'X-Gate-Session': _gateSession!,
  };

  Future<String> openGateSession(String password) async {
    final response = await _http
        .post(
          _uri('/v1/gate/session'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'password': password}),
        )
        .timeout(requestTimeout);
    if (response.statusCode != 200)
      throw ApiException(response.statusCode, response.body);
    final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
    final side = body['perspective'];
    final session = body['sessionToken'];
    if ((side != 'me' && side != 'ta') ||
        session is! String ||
        session.isEmpty) {
      throw const FormatException('Invalid gate session');
    }
    perspective = side as String;
    _gateSession = session;
    return perspective;
  }

  void clearGateSession() {
    _gateSession = null;
    perspective = 'me';
  }

  Future<Object?> _get(String path) async {
    final response = await _fetch(path);
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  Future<Map<String, Object?>> credential(String scope) async =>
      (await _get(switch (scope) {
        'content' => '/v1/content-gate',
        'gate_ta' => '/v1/gate/ta',
        _ => '/v1/gate',
      }) as Map).cast<String, Object?>();

  Future<AppRelease?> appRelease() async {
    try {
      return AppRelease.fromJson(await _get('/v1/app-version') as Map);
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Manifest> manifest() async {
    final json = await _get('/v1/manifest') as Map<String, Object?>;
    return Manifest.fromJson(json);
  }

  Future<List<EvaluationDto>> evaluations() async {
    final json = await _get('/v1/evaluations') as Map<String, Object?>;
    final list = json['evaluations'] as List<Object?>;
    return [
      for (final item in list)
        EvaluationDto.fromJson(item as Map<String, Object?>),
    ];
  }

  Future<List<CoverAssignment>> covers() async {
    return (await coverList()).assignments;
  }

  Future<({String? version, List<CoverAssignment> assignments})>
  coverList() async {
    final json = await _get('/v1/covers') as Map<String, Object?>;
    final list = json['covers'] as List<Object?>;
    return (
      version: json['coverVersion'] as String?,
      assignments: [
        for (final item in list)
          CoverAssignment.fromJson(item as Map<String, Object?>),
      ],
    );
  }

  Future<DayFileDto> dayFile(String date) async {
    final json = await _get('/v1/days/$date') as Map<String, Object?>;
    return DayFileDto.fromJson(json);
  }

  Future<DayFileDto?> cachedDayFile(String date) async {
    try {
      final value = await storage?.read(_cacheKey('/v1/days/$date'));
      if (value == null) return null;
      return _decodeDayFile(base64Decode(value));
    } catch (_) {
      return null;
    }
  }

  final _refreshingDays = <String, Future<DayFileDto?>>{};

  /// Conditional read only. A failed or invalid refresh must not replace the cache.
  Future<DayFileDto?> refreshDayFile(String date, {String? knownHash}) {
    return _refreshingDays.putIfAbsent(date, () {
      final path = '/v1/days/$date';
      return _refreshDayFile(path, knownHash).whenComplete(() {
        _refreshingDays.remove(date);
      });
    });
  }

  Future<DayFileDto?> _refreshDayFile(String path, String? hash) async {
    if (offline) throw http.ClientException('offline');
    final response = await _http
        .get(
          _uri(path),
          headers: {
            ..._headers,
            if (hash != null && RegExp(r'^[a-fA-F0-9]{1,128}$').hasMatch(hash))
              'If-None-Match': '"$hash"',
          },
        )
        .timeout(requestTimeout);
    if (response.statusCode == 304) return null;
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    final file = _decodeDayFile(response.bodyBytes);
    await storage?.write(_cacheKey(path), base64Encode(response.bodyBytes));
    return file;
  }

  DayFileDto _decodeDayFile(List<int> bytes) => DayFileDto.fromJson(
    jsonDecode(utf8.decode(bytes)) as Map<String, Object?>,
  );

  Future<List<int>> coverBytes(String coverId) async {
    return (await _fetch('/v1/covers/$coverId')).bodyBytes;
  }

  Future<UserDataPage> userData() async {
    if (storage == null) {
      final json = await _get('/v1/userdata') as Map;
      return UserDataPage([
        for (final raw in json['records'] as List? ?? [])
          UserDataRecord.fromJson(raw as Map),
      ]);
    }
    try {
      final json = await _get('/v1/userdata') as Map;
      await _journal.update((state) {
        final records =
            state.putIfAbsent('records', () => <String, dynamic>{}) as Map;
        records.clear();
        for (final raw in json['records'] as List? ?? []) {
          final id = '${raw['entity']}:${raw['entityKey']}';
          if ((records[id]?['updatedAt'] as int? ?? -1) <=
              (raw['updatedAt'] as int))
            records[id] = raw;
        }
      });
    } catch (error) {
      if (error is ApiException && error.statusCode < 500) rethrow;
      if (error is! ApiException &&
          error is! http.ClientException &&
          error is! TimeoutException)
        rethrow;
      final local = await localUserData();
      if (local.records.isEmpty) rethrow;
      usingCache = true;
    }
    return localUserData();
  }

  /// 单日重新评估。force 越过缓存键，排到队首（需求 4.10、6.3）。
  Future<void> enqueueEvaluation(String date, {bool force = false}) async {
    final response = await _http.post(
      _uri('/v1/evaluations/enqueue'),
      headers: {..._headers, 'Content-Type': 'application/json'},
      body: jsonEncode({
        'dates': [date],
        'force': force,
      }),
    );
    if (response.statusCode != 200)
      throw ApiException(response.statusCode, response.body);
  }

  Future<void> writeUserData(List<Map<String, Object?>> changes) async {
    if (storage != null) {
      await queueUserData(changes);
      await flushPending();
      return;
    }
    final response = await _http.post(
      _uri('/v1/userdata'),
      headers: {..._headers, 'Content-Type': 'application/json'},
      body: jsonEncode(changes),
    );
    if (response.statusCode != 200)
      throw ApiException(response.statusCode, response.body);
  }

  void close() {
    _closed = true;
    _retry?.cancel();
    _http.close();
    dispose();
  }
}

class UserDataRecord {
  const UserDataRecord({
    required this.entity,
    required this.key,
    required this.payload,
    required this.updatedAt,
  });

  factory UserDataRecord.fromJson(Map raw) => UserDataRecord(
    entity: raw['entity'] as String,
    key: raw['entityKey'] as String,
    payload: (raw['payload'] as Map).cast<String, Object?>(),
    updatedAt: raw['updatedAt'] as int,
  );

  final String entity;
  final String key;
  final Map<String, Object?> payload;
  final int updatedAt;
}

class UserDataPage {
  const UserDataPage(this.records);
  final List<UserDataRecord> records;
}

class AppRelease {
  const AppRelease(
    this.version,
    this.downloadUrl, {
    this.sizeBytes = 0,
    this.releaseNotes = '',
  });
  final String version;
  final String downloadUrl;
  final int sizeBytes;
  final String releaseNotes;
  factory AppRelease.fromJson(Map json) {
    final version = json['version'] as String;
    final url = json['downloadUrl'] as String;
    final uri = Uri.tryParse(url);
    if (!RegExp(r'^\d+\.\d+\.\d+(?:\+\d+)?$').hasMatch(version) ||
        uri?.scheme != 'https' ||
        uri!.host.isEmpty ||
        uri.userInfo.isNotEmpty)
      throw const FormatException('Invalid release');
    final size = json['sizeBytes'];
    final notes = json['releaseNotes'];
    if (size != null && (size is! int || size < 0) ||
        notes != null && notes is! String) {
      throw const FormatException('Invalid release metadata');
    }
    return AppRelease(
      version,
      url,
      sizeBytes: size ?? 0,
      releaseNotes: notes ?? '',
    );
  }
  bool newerThan(String current) {
    final release = version.split('+');
    final installed = current.split('+');
    final a = release.first.split('.').map(int.parse).toList();
    final b = installed.first.split('.').map(int.parse).toList();
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i] > b[i];
    }
    final releaseBuild = release.length == 2 ? int.parse(release.last) : 0;
    final installedBuild = installed.length == 2
        ? int.parse(installed.last)
        : 0;
    return releaseBuild > installedBuild;
  }
}
