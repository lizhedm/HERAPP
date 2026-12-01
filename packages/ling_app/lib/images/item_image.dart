import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/ling_client.dart';
import '../storage/local_store.dart';

class ItemImage extends StatefulWidget {
  const ItemImage({
    super.key,
    required this.client,
    required this.entity,
    required this.itemId,
    this.imageId,
    this.pending = false,
    this.revision = 0,
    this.size = 56,
  });
  final LingClient client;
  final String entity;
  final String itemId;
  final String? imageId;
  final bool pending;
  final int revision;
  final double size;
  @override
  State<ItemImage> createState() => _ItemImageState();
}

class _ItemImageState extends State<ItemImage> {
  late Future<Uint8List?> _bytes = _load();
  Future<Uint8List?> _load() => widget.client.itemImageBytes(
    widget.entity,
    widget.itemId,
    widget.imageId,
  );
  @override
  void didUpdateWidget(covariant ItemImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageId != widget.imageId ||
        oldWidget.pending != widget.pending ||
        oldWidget.revision != widget.revision)
      _bytes = _load();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.size,
    height: widget.size,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: FutureBuilder<Uint8List?>(
        future: _bytes,
        builder: (context, snapshot) => snapshot.data == null
            ? const Icon(Icons.image_outlined)
            : Image.memory(
                snapshot.data!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.broken_image_outlined),
              ),
      ),
    ),
  );
}

class ItemImageField extends StatefulWidget {
  const ItemImageField({
    super.key,
    required this.onChanged,
    this.onRemoved,
    this.preview,
  });
  final ValueChanged<Uint8List> onChanged;
  final VoidCallback? onRemoved;
  final Widget? preview;
  @override
  State<ItemImageField> createState() => _ItemImageFieldState();
}

class _ItemImageFieldState extends State<ItemImageField> {
  Uint8List? _selected;
  bool _busy = false;
  bool _removed = false;
  String? _error;
  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await DeviceStorage.channel
          .invokeMapMethod<String, dynamic>('pickImage');
      if (!mounted || result == null) return;
      final bytes = result['bytes'] as Uint8List;
      setState(() {
        _selected = bytes;
        _removed = false;
      });
      widget.onChanged(bytes);
    } on PlatformException catch (error) {
      if (mounted) setState(() => _error = error.message ?? '图片处理失败，请重试');
    } on MissingPluginException {
      if (mounted) setState(() => _error = '当前设备不支持选图');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (_selected != null)
        Image.memory(_selected!, width: 96, height: 96, fit: BoxFit.cover)
      else if (widget.preview != null && !_removed)
        widget.preview!,
      TextButton.icon(
        key: const ValueKey('item-image-pick'),
        onPressed: _busy ? null : _pick,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: Text(_busy ? '正在处理图片…' : '选择图片'),
      ),
      if (!_removed && widget.onRemoved != null)
        TextButton(
          key: const ValueKey('item-image-remove'),
          onPressed: () {
            setState(() {
              _selected = null;
              _removed = true;
            });
            widget.onRemoved!();
          },
          child: const Text('移除图片'),
        ),
      if (_error != null)
        Text(
          _error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
  );
}
