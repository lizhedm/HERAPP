import 'package:ling_core/ling_core.dart' as core;

import '../api/ling_client.dart';
import 'message_view.dart';

/// 日详情一次加载的结果：展示行与互动统计。
class DayDetail {
  const DayDetail({required this.lines, required this.stats});

  final List<ChatLine> lines;
  final core.DayStats stats;
}

/// 拉取一天的日文件，转成展示行并计算互动统计。
class DayDetailLoader {
  DayDetailLoader(this.client);

  final LingClient client;
  static const _stats = core.StatsService();

  Future<DayDetail> load(String date) async =>
      present(await client.dayFile(date));

  DayDetail present(DayFileDto file) {
    final lines = [
      for (final message in file.messages)
        presentMessage(message, perspective: client.perspective),
    ];
    final messages = [
      for (final (index, message) in file.messages.indexed)
        core.StatMessage(
          id: message.id,
          senderId: message.senderId,
          timestampSeconds:
              DateTime.parse(message.timestamp).millisecondsSinceEpoch / 1000,
          type: core.MessageType.parse(message.type),
          content: lines[index].unsupported ? '' : lines[index].text,
        ),
    ];
    return DayDetail(
      lines: lines,
      stats: _stats.compute(messages, sides: ('me', 'ta')),
    );
  }
}
