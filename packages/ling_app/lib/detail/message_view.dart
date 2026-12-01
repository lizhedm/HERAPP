import 'package:ling_core/ling_core.dart' as core;
import 'package:xml/xml.dart';

import '../api/ling_client.dart';

/// 日详情中的展示行，仅包含界面需要的字段。
class ChatLine {
  const ChatLine({
    required this.id,
    required this.time,
    required this.mine,
    required this.kind,
    required this.text,
    this.meta,
    this.quoteAuthor,
    this.quoteSummary,
    this.unsupported = false,
  });

  final String id;
  final String time;
  final bool mine;
  final core.MessageType kind;
  final String text;
  final String? meta;
  final String? quoteAuthor;
  final String? quoteSummary;
  final bool unsupported;

  String? get quote {
    if (quoteSummary == null) return null;
    return quoteAuthor == null ? quoteSummary : '$quoteAuthor：$quoteSummary';
  }

  bool get centered =>
      kind == core.MessageType.SYSTEM || kind == core.MessageType.CALL;
}

final _wechatXml = RegExp(
  r'^\s*(?:<\?xml\b|<(?:msg|appmsg|sysmsg|voipmsg|VoIPBubbleMsg)\b)',
);
final _xmlElement = RegExp(r'^\s*(?:<\?xml\b|<[A-Za-z_][\w:.-]*(?:\s|/?>))');

ChatLine presentMessage(DayMessageDto message, {String perspective = 'me'}) {
  final type = core.MessageType.parse(message.type);
  ChatLine line(
    String text, {
    String? meta,
    String? quoteAuthor,
    String? quoteSummary,
    bool unsupported = false,
  }) => ChatLine(
    id: message.id,
    time: _hhmm(message.timestamp),
    mine: type != core.MessageType.SYSTEM && message.senderId == perspective,
    kind: type,
    text: text,
    meta: meta,
    quoteAuthor: quoteAuthor,
    quoteSummary: quoteSummary,
    unsupported: unsupported,
  );

  final content = message.content;
  final structured = (type == core.MessageType.TEXT ? _wechatXml : _xmlElement)
      .hasMatch(content);
  final root = structured ? _parseXml(content) : null;
  if (structured && root == null) {
    return line('暂不支持展示这条消息', unsupported: true);
  }
  final app = _element(root, 'appmsg') ?? root;
  final title = _field(app, 'title');

  return switch (type) {
    core.MessageType.TEXT => switch (root) {
      null => line(content),
      _ when title != null => _reply(app, title, line),
      _ => line('暂不支持展示这条消息', unsupported: true),
    },
    core.MessageType.IMAGE => line(
      '图片',
      meta: _imageSize(_element(root, 'img')),
    ),
    core.MessageType.VOICE => line(
      '语音',
      meta: _voice(_element(root, 'voicemsg')),
    ),
    core.MessageType.VIDEO => line(
      '视频',
      meta: _video(_element(root, 'videomsg')),
    ),
    core.MessageType.STICKER => line('表情'),
    core.MessageType.LINK =>
      title?.startsWith('当前版本不支持展示该内容') ?? false
          ? line('链接 · 当前无法展示内容')
          : line(title ?? '链接', meta: _field(app, 'des')),
    core.MessageType.FILE => line(
      title ?? '文件',
      meta: _fileSize(_field(_element(app, 'appattach') ?? app, 'totallen')),
    ),
    core.MessageType.LOCATION => line(
      _element(root, 'location')?.getAttribute('poiname') ?? '位置',
      meta: _element(root, 'location')?.getAttribute('label'),
    ),
    core.MessageType.TRANSFER => _transfer(
      _element(app, 'wcpayinfo') ?? app,
      line,
    ),
    core.MessageType.RED_PACKET => line('微信红包'),
    core.MessageType.CALL => line(
      _call(_element(root, 'VoIPBubbleMsg') ?? root),
    ),
    core.MessageType.SYSTEM => line(
      root == null
          ? content
          : _field(_element(root, 'revokemsg') ?? root, 'content') ?? '系统消息',
    ),
    core.MessageType.OTHER => line('其他消息'),
  };
}

XmlElement? _parseXml(String text) {
  try {
    return XmlDocument.parse(text.trim()).rootElement;
  } on XmlException {
    return null;
  } on StateError {
    return null;
  }
}

XmlElement? _element(XmlElement? parent, String name) =>
    parent?.name.local == name ? parent : parent?.getElement(name);

String? _field(XmlElement? parent, String name) {
  final text = parent?.getElement(name)?.innerText.trim();
  return text == null || text.isEmpty ? null : text;
}

ChatLine _reply(
  XmlElement? app,
  String title,
  ChatLine Function(String, {String? quoteAuthor, String? quoteSummary}) line,
) {
  final reference = app?.getElement('refermsg');
  return line(
    title,
    quoteAuthor: _field(reference, 'displayname'),
    quoteSummary: reference == null ? null : _quoteSummary(reference),
  );
}

String _quoteSummary(XmlElement reference) {
  final media = switch (_field(reference, 'type')) {
    '3' => '[图片]',
    '34' => '[语音]',
    '43' || '62' => '[视频]',
    '47' => '[表情]',
    _ => null,
  };
  if (media != null) return media;

  final content = reference.getElement('content');
  final text = content?.innerText.trim() ?? '';
  final nestedXml =
      content?.childElements.firstOrNull ??
      (_xmlElement.hasMatch(text) ? _parseXml(text) : null);
  if (nestedXml != null) {
    if (_element(nestedXml, 'img') != null) return '[图片]';
    if (_element(nestedXml, 'voicemsg') != null) return '[语音]';
    if (_element(nestedXml, 'videomsg') != null) return '[视频]';
    if (_element(nestedXml, 'emoji') != null) return '[表情]';
    if (_field(_element(nestedXml, 'appmsg'), 'type') == '6') return '[文件]';
    return '[消息]';
  }
  if (text.isEmpty ||
      _wechatXml.hasMatch(text) ||
      _field(reference, 'type') == '49') {
    return '[消息]';
  }
  return text;
}

String? _imageSize(XmlElement? image) {
  final width = image?.getAttribute('cdnthumbwidth');
  final height = image?.getAttribute('cdnthumbheight');
  if (width == null || height == null) return null;
  return '$width × $height';
}

String? _voice(XmlElement? voice) {
  final millis = int.tryParse(voice?.getAttribute('voicelength') ?? '');
  if (millis == null || millis < 0) return null;
  return _duration((millis / 1000).round().clamp(1, 1 << 31));
}

String? _video(XmlElement? video) {
  final seconds = int.tryParse(video?.getAttribute('playlength') ?? '');
  return seconds == null || seconds < 0 ? null : _duration(seconds);
}

String _duration(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final rest = seconds % 60;
  final mm = minutes.toString().padLeft(hours > 0 ? 2 : 1, '0');
  final ss = rest.toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
}

String? _fileSize(String? value) {
  final bytes = int.tryParse(value ?? '');
  if (bytes == null || bytes < 0) return null;
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
}

ChatLine _transfer(
  XmlElement? payment,
  ChatLine Function(String, {String? meta}) line,
) {
  final state = switch (_field(payment, 'paysubtype')) {
    '1' => '待收款',
    '3' => '已收款',
    '4' => '已退还',
    _ => null,
  };
  return line(_field(payment, 'feedesc') ?? '微信转账', meta: state);
}

String _call(XmlElement? call) {
  final kind = _field(call, 'room_type') == '1' ? '视频通话' : '语音通话';
  final result = _field(call, 'msg');
  return result == null ? kind : '$kind · $result';
}

String _hhmm(String timestamp) {
  final parsed = DateTime.tryParse(timestamp)?.toLocal();
  if (parsed == null) return '';
  final hour = parsed.hour.toString().padLeft(2, '0');
  final minute = parsed.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
