import 'package:flutter/services.dart';

import '../api/ling_client.dart';
import '../storage/local_store.dart';

class UpdateProgress {
  const UpdateProgress(this.downloaded, this.total);
  final int downloaded;
  final int total;
  int get percent => total <= 0 ? 0 : (downloaded * 100 ~/ total).clamp(0, 100);
}

abstract interface class UpdateGateway {
  Stream<UpdateProgress> get progress;
  Future<bool> cached(AppRelease release);
  Future<void> download(AppRelease release);
  Future<void> cancel();
  Future<void> install(AppRelease release);
}

class NativeUpdateGateway implements UpdateGateway {
  const NativeUpdateGateway();
  static const _events = EventChannel('app.lingling/update-progress');

  @override
  Stream<UpdateProgress> get progress => _events.receiveBroadcastStream().map((
    event,
  ) {
    final values = (event as Map).cast<String, dynamic>();
    return UpdateProgress(values['downloaded'] as int, values['total'] as int);
  });

  Map<String, Object> _args(AppRelease release) => {
    'version': release.version,
    'url': release.downloadUrl,
    'sizeBytes': release.sizeBytes,
  };

  @override
  Future<bool> cached(AppRelease release) async =>
      await DeviceStorage.channel.invokeMethod<bool>(
        'cachedUpdate',
        _args(release),
      ) ??
      false;

  @override
  Future<void> download(AppRelease release) => DeviceStorage.channel
      .invokeMethod<void>('downloadUpdate', _args(release));

  @override
  Future<void> cancel() =>
      DeviceStorage.channel.invokeMethod<void>('cancelUpdate');

  @override
  Future<void> install(AppRelease release) =>
      DeviceStorage.channel.invokeMethod<void>('installUpdate', _args(release));
}
