import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'design_glyphs.dart';

String designText(Object? value) =>
    const HtmlEscape().convert('${value ?? ''}');

String designIcon(String name, {int size = 18}) =>
    '<span class="uii" style="--ui-size:${size}px" aria-hidden="true">'
    '<svg viewBox="0 0 24 24">${designUiGlyphs[name] ?? ''}</svg></span>';

class DesignNavigation extends InheritedWidget {
  const DesignNavigation({
    super.key,
    required this.selected,
    required this.onSelect,
    required super.child,
  });

  static const _destinations = [
    ('时间墙', 'nWall'),
    ('趋势', 'nTrend'),
    ('喜好礼物', 'nPref'),
    ('回忆', 'nMem'),
    ('设置', 'nSet'),
  ];

  final int selected;
  final ValueChanged<int> onSelect;

  static DesignNavigation? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesignNavigation>();

  String markup({required bool rail}) =>
      '<nav class="${rail ? 'rail-nav' : 'navbar'}" aria-label="主导航">'
      '${rail ? '<div class="rail-brand" aria-hidden="true">LL</div>' : ''}'
      '${[for (final (index, (label, icon)) in _destinations.indexed) '<button type="button" data-destination="$index"${selected == index ? ' class="on" aria-current="page"' : ''}><span class="nav-ic">${designIcon(icon, size: 21)}</span><span>$label</span></button>'].join()}'
      '</nav>';

  void select(String value) {
    final index = int.tryParse(value);
    if (index != null && index >= 0 && index < _destinations.length)
      onSelect(index);
  }

  @override
  bool updateShouldNotify(DesignNavigation oldWidget) =>
      oldWidget.selected != selected || oldWidget.onSelect != onSelect;
}

class DesignPage {
  DesignPage(this.id, {this.focusId});

  final String id;
  final String? focusId;
  final _actions = <VoidCallback>[];
  final _inputs = <ValueChanged<String>>[];
  String html = '';
  String overlay = '';
  String sidebar = '';
  String formContext = '';
  VoidCallback? dismiss;

  String input(ValueChanged<String> callback) {
    final index = _inputs.length;
    _inputs.add(callback);
    return 'data-input="$index"';
  }

  void dispatchInput(String? input, String value) {
    final index = int.tryParse(input ?? '');
    if (index != null && index >= 0 && index < _inputs.length) {
      _inputs[index](value);
    }
  }

  String action(VoidCallback? callback, {String event = 'action'}) {
    if (callback == null) return '';
    final id = _actions.length;
    _actions.add(callback);
    return 'data-$event="$id"';
  }

  void dispatch(String? action) {
    final index = int.tryParse(action ?? '');
    if (index != null && index >= 0 && index < _actions.length)
      _actions[index]();
  }

  String button(
    String label,
    VoidCallback? callback, {
    String css = 'btn',
    bool? selected,
  }) =>
      '<button type="button" class="$css${selected == true ? ' on' : ''}" ${action(callback)}'
      '${callback == null ? ' disabled' : ''}${selected == null ? '' : ' aria-pressed="$selected"'}>'
      '${designText(label)}</button>';

  String iconButton(
    String icon,
    String label,
    VoidCallback? callback, {
    String css = 'iconbtn',
  }) =>
      '<button type="button" class="$css" aria-label="${designText(label)}" title="${designText(label)}" '
      '${action(callback)}${callback == null ? ' disabled' : ''}>$icon</button>';

  String empty(
    String title,
    String detail,
    String label,
    VoidCallback? callback, {
    bool filtered = false,
  }) =>
      '<div class="empty"><div class="em-art ${filtered ? 'filter' : 'none'}" aria-hidden="true">'
      '<i class="e1"></i><i class="e2"></i><i class="e3"></i><i class="e4"></i></div>'
      '<h3>${designText(title)}</h3><p>${designText(detail)}</p>'
      '<div class="em-acts">${button(label, callback, css: 'btn fill')}</div></div>';

  String period(
    String label,
    String sub,
    VoidCallback? previous,
    VoidCallback? next, {
    VoidCallback? onLabel,
  }) {
    final title =
        '<b>${designText(label)}</b>${sub.isEmpty ? '' : '<em>$sub</em>'}';
    final center = onLabel == null
        ? '<div class="pn-cur readonly">$title</div>'
        : '<button type="button" class="pn-cur up" ${action(onLabel)}>$title</button>';
    return '<div class="pnav">${iconButton(designIcon('chevL'), '上一个周期', previous, css: 'pn-btn')}'
        '$center${iconButton(designIcon('chevR'), '下一个周期', next, css: 'pn-btn')}</div>';
  }
}

/// Keeps the overlay in the same document as its source page.
class DesignOverlay {
  DesignOverlay(this.onChange);

  final VoidCallback onChange;
  String Function(DesignPage)? _render;
  VoidCallback? _cancel;

  Future<T?> show<T>(String Function(DesignPage, ValueChanged<T?>) build) {
    _cancel?.call();
    final result = Completer<T?>();
    void close(T? value) {
      if (result.isCompleted) return;
      _render = null;
      _cancel = null;
      result.complete(value);
      onChange();
    }

    _render = (page) => build(page, close);
    _cancel = () => close(null);
    onChange();
    return result.future;
  }

  void attach(DesignPage page) {
    final render = _render;
    if (render == null) return;
    page.dismiss = _cancel;
    page.overlay = render(page);
  }
}

typedef DesignMenuItem<T> = ({
  T value,
  String label,
  String icon,
  String? detail,
  bool danger,
});

String designConfirmation(
  DesignPage page, {
  required String title,
  required String message,
  List<String> notes = const [],
  String cancel = '取消',
  String confirm = '删除',
  required VoidCallback onCancel,
  required VoidCallback onConfirm,
}) =>
    '<div class="scrim" ${page.action(onCancel)}></div>'
    '<section class="dialog" role="alertdialog" aria-modal="true" aria-labelledby="dialog-title" tabindex="-1">'
    '<h3 id="dialog-title">${designText(title)}</h3><p>${designText(message)}</p>'
    '${notes.isEmpty ? '' : '<ul class="dlg-notes">${notes.map((note) => '<li>${designText(note)}</li>').join()}</ul>'}'
    '<div class="dlg-acts">${page.button(cancel, onCancel)}${page.button(confirm, onConfirm, css: 'btn fill danger')}</div></section>';

String designActionPanel<T>(
  DesignPage page, {
  required String title,
  String? subtitle,
  required String anchor,
  String? placement,
  required bool wide,
  required List<DesignMenuItem<T>> items,
  required ValueChanged<T?> close,
}) {
  final kind = wide ? 'menu' : 'sheet';
  final first = wide
      ? '<div class="ovl-catch" ${page.action(() => close(null))}></div>'
      : '<div class="scrim" ${page.action(() => close(null))}></div>';
  return '$first<section class="$kind" role="dialog" aria-modal="${!wide}" aria-labelledby="dialog-title" tabindex="-1" data-anchor-id="${designText(anchor)}"${placement == null ? '' : ' data-placement="${designText(placement)}"'}>'
      '${wide ? '' : '<span class="sheet-grip"></span>'}<div class="$kind-head"><b id="dialog-title">${designText(title)}</b>'
      '${subtitle == null ? '' : '<em>${designText(subtitle)}</em>'}</div><div class="${wide ? 'menu-rows' : 'sheet-body rows'}">'
      '${items.map((item) => '<button type="button" class="$kind-row${item.danger ? ' danger' : ''}" ${page.action(() => close(item.value))}>'
          '<span class="ic">${designIcon(item.icon)}</span><span class="tx"><b>${designText(item.label)}</b>'
          '${item.detail == null ? '' : '<em>${designText(item.detail)}</em>'}</span></button>').join()}</div>'
      '${wide ? '' : '<div class="sheet-foot plain">${page.button('取消', () => close(null), css: 'sheet-row cancel')}</div>'}</section>';
}

String designField(
  String id,
  String label,
  String control, {
  String? counter,
  String? error,
  String? hint,
  bool required = false,
}) =>
    '<div class="field"><label for="$id">${designText(label)}${required ? '<span class="req">*</span>' : ''}</label>'
    '$control${error == null ? '' : '<p class="err-tx" role="alert">${designText(error)}</p>'}'
    '${counter == null ? '' : '<span class="counter num">${designText(counter)}</span>'}'
    '${hint == null ? '' : '<p class="hint">${designText(hint)}</p>'}</div>';

String designTextField(
  DesignPage page,
  String id,
  String value,
  ValueChanged<String> change, {
  String placeholder = '',
  bool area = false,
  bool invalid = false,
  String type = 'text',
}) {
  final attrs =
      'id="$id" class="input${area ? ' area' : ''}${invalid ? ' err' : ''}" '
      'placeholder="${designText(placeholder)}" ${page.input(change)}${invalid ? ' aria-invalid="true"' : ''}';
  return area
      ? '<textarea $attrs>${designText(value)}</textarea>'
      : '<input type="$type" $attrs value="${designText(value)}">';
}

String designSelect<T>(
  DesignPage page,
  String id,
  List<T> values,
  T selected,
  String Function(T) label,
  ValueChanged<T> change,
) {
  return '<select id="$id" class="input sel" ${page.input((index) {
    final value = int.tryParse(index);
    if (value != null && value >= 0 && value < values.length) change(values[value]);
  })}>${values.indexed.map((item) => '<option value="${item.$1}"${item.$2 == selected ? ' selected' : ''}>'
      '${designText(label(item.$2))}</option>').join()}</select>';
}

String designFormFoot(
  DesignPage page,
  VoidCallback cancel,
  VoidCallback? save,
) =>
    '<footer class="formfoot">${page.button('取消', cancel)}${page.button('保存', save, css: 'btn fill')}</footer>';

String designImagePicker(
  DesignPage page,
  Uint8List? image,
  VoidCallback onPick, {
  VoidCallback? onRemove,
}) =>
    '<div class="imgpick"><button type="button" class="ip-add" '
    'aria-label="${image == null ? '添加图片' : '更换图片'}" ${page.action(onPick)}>'
    '${image == null ? '${designIcon('plus')}<span>添加图片</span>' : '<img alt="已选择的图片" style="width:100%;height:100%;object-fit:cover" src="data:image/jpeg;base64,${base64Encode(image)}">'}'
    '</button>${image == null || onRemove == null ? '' : page.button('移除图片', onRemove, css: 'btn text')}</div>';

String designHeader(
  String title, {
  String? subtitle,
  String leading = '',
  String actions = '',
  bool large = true,
}) => large
    ? '<header class="appbar large"><div class="ab-row">$leading'
          '<h1 class="ab-ttl xl">${designText(title)}</h1>$actions</div>'
          '${subtitle == null ? '' : '<p class="ab-sub">${designText(subtitle)}</p>'}</header>'
    : '<header class="appbar">$leading<h1 class="ab-ttl">${designText(title)}</h1>$actions</header>';
