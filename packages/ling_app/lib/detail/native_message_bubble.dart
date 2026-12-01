import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../theme/ling_theme.dart';
import 'message_view.dart';

class NativeMessageBubble extends StatelessWidget {
  const NativeMessageBubble({super.key, required this.line, this.previous});

  final ChatLine line;
  final ChatLine? previous;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    if (line.centered && !line.unsupported) {
      final text = line.kind == core.MessageType.CALL && line.time.isNotEmpty
          ? '${line.time} · ${line.text}'
          : line.text;
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 1, 8, 11),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.onSurfaceVariant,
            fontSize: 10.5,
            height: 1.5,
          ),
        ),
      );
    }
    final grouped =
        previous != null &&
        !previous!.centered &&
        previous!.mine == line.mine &&
        previous!.time == line.time;
    return Align(
      alignment: line.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: .84,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: line.mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (!grouped && line.time.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(
                    left: line.mine ? 0 : 34,
                    right: line.mine ? 34 : 0,
                    bottom: 3,
                  ),
                  child: Text(
                    line.time,
                    style: TextStyle(
                      color: palette.onSurfaceVariant,
                      fontFamily: palette.numberFont,
                      fontWeight: FontWeight.w500,
                      fontSize: 10,
                    ),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                textDirection: line.mine
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                children: [
                  SizedBox(
                    width: 26,
                    height: 26,
                    child: grouped ? null : _avatar(palette),
                  ),
                  const SizedBox(width: 8),
                  Flexible(child: _bubble(palette)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatar(LingPalette palette) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: line.mine ? palette.primary : palette.surfaceContainerHigh,
    ),
    child: Center(
      child: Text(
        line.mine ? '我' : 'TA',
        style: TextStyle(
          color: line.mine ? palette.onPrimary : palette.onSurfaceVariant,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );

  Widget _bubble(LingPalette palette) {
    final media =
        !line.unsupported &&
        (line.kind == core.MessageType.IMAGE ||
            line.kind == core.MessageType.VIDEO);
    final sticker = !line.unsupported && line.kind == core.MessageType.STICKER;
    final colored = line.mine && !media && !sticker && !line.unsupported;
    final ink = colored ? palette.onPrimaryContainer : palette.onSurface;
    final radius = palette.cardRadius * .78;
    Widget child = Text(line.text);
    if (line.unsupported) {
      child = Text(
        line.text,
        style: TextStyle(
          color: palette.onSurfaceVariant,
          fontSize: 11,
          fontStyle: FontStyle.italic,
        ),
      );
    } else if (line.quoteSummary case final quote?) {
      child = _quote(palette, ink, quote);
    } else if (media) {
      child = _media(palette);
    } else if (sticker) {
      child = SizedBox(
        key: ValueKey('sticker-${line.id}'),
        width: 72,
        height: 72,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.sentiment_satisfied_alt, size: 20),
            const SizedBox(height: 3),
            Text(
              line.text,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    } else if (line.kind == core.MessageType.VOICE) {
      child = SizedBox(
        width: 110,
        child: Row(
          children: [
            Icon(Icons.graphic_eq, color: ink, size: 15),
            const SizedBox(width: 7),
            Flexible(child: Text(line.text)),
            if (line.meta case final duration?) ...[
              const Spacer(),
              Text(
                duration,
                style: TextStyle(
                  fontFamily: palette.numberFont,
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
            ],
          ],
        ),
      );
    } else {
      final card = switch (line.kind) {
        core.MessageType.LINK => (Icons.link, '链接'),
        core.MessageType.FILE => (Icons.insert_drive_file_outlined, '文件'),
        core.MessageType.LOCATION => (Icons.place_outlined, '位置'),
        core.MessageType.TRANSFER => (Icons.payment_outlined, '转账'),
        core.MessageType.RED_PACKET => (Icons.card_giftcard, '红包'),
        _ => null,
      };
      if (card != null) child = _card(palette, ink, card.$1, card.$2);
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: media || sticker
          ? EdgeInsets.zero
          : EdgeInsets.fromLTRB(11, line.quoteSummary != null ? 6 : 8, 11, 8),
      decoration: BoxDecoration(
        color: line.unsupported
            ? null
            : colored
            ? palette.primaryContainer
            : palette.surfaceContainer,
        border: Border.all(
          color: colored ? Colors.transparent : palette.outlineVariant,
        ),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(radius),
          topRight: Radius.circular(radius),
          bottomLeft: Radius.circular(line.mine ? radius : radius.clamp(0, 5)),
          bottomRight: Radius.circular(line.mine ? radius.clamp(0, 5) : radius),
        ),
      ),
      child: DefaultTextStyle(
        style: TextStyle(
          color: ink,
          fontFamily: palette.bodyFont,
          fontSize: 12,
          height: 1.55,
        ),
        child: child,
      ),
    );
  }

  Widget _quote(LingPalette palette, Color ink, String quote) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: line.mine ? ink : palette.primary,
              width: 2,
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(8, 1, 0, 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (line.quoteAuthor case final author?)
              Text(
                author,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            Text(
              quote,
              style: TextStyle(
                fontSize: 11,
                height: 1.45,
                color: ink.withValues(alpha: .72),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 5),
      Text(line.text),
    ],
  );

  Widget _media(LingPalette palette) {
    final video = line.kind == core.MessageType.VIDEO;
    return SizedBox(
      key: ValueKey('media-${line.id}'),
      width: video ? 188 : 168,
      height: video ? 108 : 112,
      child: CustomPaint(
        painter: _MediaStripes(
          palette.surfaceContainerLow,
          palette.outlineVariant,
        ),
        child: Stack(
          children: [
            Center(
              child: Icon(
                video ? Icons.play_arrow_outlined : Icons.image_outlined,
                color: palette.onSurface.withValues(alpha: .55),
                size: 16,
              ),
            ),
            Positioned(
              left: 8,
              bottom: 7,
              child: Container(
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(palette.cardRadius * .3),
                ),
                padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.text,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (line.meta case final meta?)
                      Text(
                        video ? '▶ $meta' : meta,
                        style: TextStyle(
                          fontFamily: palette.numberFont,
                          fontSize: 10.5,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(LingPalette palette, Color ink, IconData icon, String label) =>
      SizedBox(
        width: 182,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(width: 22, child: Icon(icon, color: ink, size: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.text,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (line.meta case final meta?)
                        Text(
                          meta,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: line.mine ? ink : palette.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Divider(
              height: 7,
              color: line.mine
                  ? ink.withValues(alpha: .25)
                  : palette.outlineVariant,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: line.mine ? ink : palette.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
}

class _MediaStripes extends CustomPainter {
  const _MediaStripes(this.background, this.stripe);

  final Color background;
  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final paint = Paint()..color = stripe;
    for (var x = -size.height; x < size.width; x += 11.3) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_MediaStripes oldDelegate) =>
      background != oldDelegate.background || stripe != oldDelegate.stripe;
}
