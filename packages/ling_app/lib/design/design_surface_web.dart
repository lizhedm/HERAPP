import 'dart:async';
import 'dart:js_interop';

import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'design_page.dart';

const useDesignSurface = true;

// PointerEvent 在 Chromium 中允许小数坐标。
extension type _PointerPosition(JSObject _) implements JSObject {
  external double get clientX;
  external double get clientY;
}

extension type _TextControl(JSObject _) implements JSObject {
  external String get value;
  external int? get selectionStart;
  external int? get selectionEnd;
  external void setSelectionRange(int start, int end);
}

extension type _InputComposition(JSObject _) implements JSObject {
  external bool? get isComposing;
}

class DesignSurface extends StatefulWidget {
  const DesignSurface({super.key, required this.page, required this.theme});
  final DesignPage page;
  final core.Theme theme;

  @override
  State<DesignSurface> createState() => _DesignSurfaceState();
}

class _DesignSurfaceState extends State<DesignSurface> {
  web.HTMLIFrameElement? _frame;
  web.HTMLElement? _pane;
  web.HTMLElement? _overlays;
  web.HTMLElement? _sidebar;
  web.HTMLElement? _formContext;
  web.HTMLElement? _rail;
  web.HTMLElement? _bar;
  DesignNavigation? _navigation;
  int? _selectedDestination;
  String? _pageId;
  String? _focusId;
  Timer? _hold;
  double _downX = 0;
  double _downY = 0;
  bool _held = false;
  bool _active = true;
  String _device = 'phone';
  String _overlayMarkup = '';
  String _mainMarkup = '';
  String _sidebarMarkup = '';
  String _formContextMarkup = '';

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _navigation = DesignNavigation.maybeOf(context);
    _render();
  }

  @override
  void didUpdateWidget(covariant DesignSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    _render();
  }

  @override
  Widget build(BuildContext context) {
    _active = ModalRoute.isCurrentOf(context) ?? true;
    final width = MediaQuery.sizeOf(context).width;
    final device = width >= 1100
        ? 'desktop'
        : width >= 768
        ? 'tablet'
        : 'phone';
    if (device != _device) {
      _device = device;
      _frame?.contentDocument?.body?.setAttribute('data-d', _device);
      _positionMenu();
    }
    _frame?.style.pointerEvents = _active ? 'auto' : 'none';
    return HtmlElementView.fromTagName(
      tagName: 'iframe',
      onElementCreated: (element) {
        final frame = element as web.HTMLIFrameElement;
        _frame = frame;
        frame.title = 'LingLing';
        frame.setAttribute('sandbox', 'allow-same-origin');
        frame.style
          ..width = '100%'
          ..height = '100%'
          ..border = '0'
          ..pointerEvents = _active ? 'auto' : 'none';
        frame.addEventListener('load', ((web.Event event) => _ready()).toJS);
        frame.srcdoc = _document.toJS;
      },
    );
  }

  void _ready() {
    if (!mounted) return;
    final document = _frame?.contentDocument;
    final pane = document?.getElementById('page-pane') as web.HTMLElement?;
    if (document == null || pane == null) return;
    _pane = pane;
    _overlays = document.getElementById('page-overlays') as web.HTMLElement?;
    _sidebar = document.getElementById('page-sidebar') as web.HTMLElement?;
    _formContext = document.getElementById('page-context') as web.HTMLElement?;
    _rail = document.getElementById('page-rail') as web.HTMLElement?;
    _bar = document.getElementById('page-nav') as web.HTMLElement?;
    document.body?.setAttribute('data-d', _device);
    void on(String name, void Function(web.Event event) callback) =>
        document.addEventListener(name, callback.toJS);
    on('click', (event) {
      final destination = _target(
        event,
        '[data-destination]',
      )?.getAttribute('data-destination');
      if (destination != null) {
        _navigation?.select(destination);
        return;
      }
      final item = _target(event, '[data-action]');
      if (!_held) widget.page.dispatch(item?.getAttribute('data-action'));
      _held = false;
    });
    on('keydown', (event) {
      final key = event as web.KeyboardEvent;
      if (key.key == 'Escape' && widget.page.dismiss != null) {
        event.preventDefault();
        widget.page.dismiss!.call();
      } else if (key.key == 'F10' && key.shiftKey) {
        final item = _target(event, '[data-hold]');
        if (item != null) {
          event.preventDefault();
          widget.page.dispatch(item.getAttribute('data-hold'));
        }
      } else if (key.key == 'Enter' || key.key == ' ') {
        final item = _target(event, '[role="button"][data-action]');
        if (item != null && _target(event, 'button') == null) {
          event.preventDefault();
          widget.page.dispatch(item.getAttribute('data-action'));
        }
      }
    });
    void fieldInput(web.Event event) {
      final item = _target(event, '[data-input]');
      if (item != null) {
        widget.page.dispatchInput(
          item.getAttribute('data-input'),
          _TextControl(item).value,
        );
      }
    }

    on('input', (event) {
      final item = _target(event, '[data-input]');
      if (item != null &&
          item.tagName != 'SELECT' &&
          _InputComposition(event).isComposing != true) {
        fieldInput(event);
      }
    });
    on('change', (event) {
      if (_target(event, 'select[data-input]') != null) fieldInput(event);
    });
    on('compositionend', fieldInput);
    on('contextmenu', (event) {
      final item = _target(event, '[data-hold]');
      if (item == null) return;
      event.preventDefault();
      _hold?.cancel();
      if (!_held) widget.page.dispatch(item.getAttribute('data-hold'));
      _held = true;
    });
    on('pointerdown', (event) {
      _hold?.cancel();
      _held = false;
      final item = _target(event, '[data-hold]');
      final pointer = event as web.PointerEvent;
      if (pointer.button != 0 ||
          item == null ||
          _target(event, 'button') != null)
        return;
      final position = _PointerPosition(pointer);
      _downX = position.clientX;
      _downY = position.clientY;
      _hold = Timer(const Duration(milliseconds: 520), () {
        _held = true;
        widget.page.dispatch(item.getAttribute('data-hold'));
      });
    });
    on('pointermove', (event) {
      final position = _PointerPosition(event);
      if ((position.clientX - _downX).abs() +
              (position.clientY - _downY).abs() >
          12)
        _hold?.cancel();
    });
    for (final name in ['pointerup', 'pointercancel', 'dragstart']) {
      on(name, (_) => _hold?.cancel());
    }
    _render();
  }

  web.Element? _target(web.Event event, String selector) {
    final target = event.target;
    if (target == null ||
        (target as web.Node).nodeType != web.Node.ELEMENT_NODE)
      return null;
    return (target as web.Element).closest(selector);
  }

  void _render() {
    final pane = _pane;
    if (pane == null) return;
    final document = _frame?.contentDocument;
    document?.documentElement?.setAttribute('data-theme', widget.theme.name);
    final page = widget.page;
    final selected = _navigation?.selected;
    if (selected != _selectedDestination) {
      _rail?.innerHTML = (_navigation?.markup(rail: true) ?? '').toJS;
      _bar?.innerHTML = (_navigation?.markup(rail: false) ?? '').toJS;
      _selectedDestination = selected;
    }
    final active = document?.activeElement;
    final focusId = active?.id;
    final text =
        active?.matches('textarea, input[type="text"], input[type="search"]') ==
            true
        ? _TextControl(active!)
        : null;
    final start = text?.selectionStart;
    final end = text?.selectionEnd;
    final overlayChanged = page.overlay != _overlayMarkup;
    final opening = page.overlay.isNotEmpty && _overlayMarkup.isEmpty;
    final oldAnchor = _overlays
        ?.querySelector('[data-anchor-id]')
        ?.getAttribute('data-anchor-id');
    if (page.html != _mainMarkup || page.id != _pageId) {
      _replace(pane, page.html, '.content', keepScroll: page.id == _pageId);
      _mainMarkup = page.html;
    }
    if (overlayChanged && _overlays != null) {
      _replace(_overlays!, page.overlay, '.sheet-body, .menu-rows');
      _overlayMarkup = page.overlay;
    }
    if (page.sidebar != _sidebarMarkup && _sidebar != null) {
      _replace(_sidebar!, page.sidebar, '.sp-body');
      _sidebarMarkup = page.sidebar;
    }
    if (page.formContext != _formContextMarkup && _formContext != null) {
      _replace(_formContext!, page.formContext, '.content');
      _formContextMarkup = page.formContext;
    }
    pane.classList.toggle('pane-detail', page.formContext.isNotEmpty);
    pane.toggleAttribute('inert', page.overlay.isNotEmpty);
    _sidebar?.toggleAttribute('inert', page.overlay.isNotEmpty);
    _rail?.toggleAttribute('inert', page.overlay.isNotEmpty);
    _bar?.toggleAttribute('inert', page.overlay.isNotEmpty);
    final focused = focusId == null || focusId.isEmpty
        ? null
        : document?.getElementById(focusId) as web.HTMLElement?;
    if (opening ||
        (overlayChanged && page.overlay.isNotEmpty && focused == null)) {
      (_overlays?.querySelector(
        '[role="dialog"], [role="alertdialog"]',
      ) as web.HTMLElement?)?.focus();
    } else if (focused != null && focused != active && page.id == _pageId) {
      focused.focus(web.FocusOptions(preventScroll: true));
      if (start != null &&
          end != null &&
          focused.matches(
            'textarea, input[type="text"], input[type="search"]',
          )) {
        _TextControl(focused).setSelectionRange(start, end);
      }
    } else if (overlayChanged && page.overlay.isEmpty && oldAnchor != null) {
      (document?.getElementById(oldAnchor) as web.HTMLElement?)?.focus(
        web.FocusOptions(preventScroll: true),
      );
    }
    _positionMenu();
    if (page.focusId != null &&
        (_pageId != page.id || page.focusId != _focusId)) {
      document?.getElementById(page.focusId!)?.scrollIntoView();
    }
    _pageId = page.id;
    _focusId = page.focusId;
  }

  void _replace(
    web.HTMLElement host,
    String html,
    String scrollSelector, {
    bool keepScroll = true,
  }) {
    final scroll = keepScroll
        ? host.querySelector(scrollSelector)?.scrollTop ?? 0.0
        : 0.0;
    host.innerHTML = html.toJS;
    host.querySelector(scrollSelector)?.scrollTop = scroll;
  }

  void _positionMenu() {
    final document = _frame?.contentDocument;
    final menu =
        _overlays?.querySelector('.menu[data-anchor-id]') as web.HTMLElement?;
    if (document == null || menu == null) return;
    final body = document.body!;
    final anchor = document
        .getElementById(menu.getAttribute('data-anchor-id') ?? '')
        ?.getBoundingClientRect();
    final box = menu.getBoundingClientRect();
    final width = body.clientWidth.toDouble();
    final height = body.clientHeight.toDouble();
    const gap = 8.0;
    if (width <= 0 || height <= 0) return;
    final placement = menu.getAttribute('data-placement');
    final below = placement == 'below' || placement == 'below-end';
    final x = anchor == null
        ? width - box.width - gap
        : below
        ? placement == 'below-end'
              ? anchor.right - box.width
              : anchor.left
        : anchor.right + box.width + gap <= width
        ? anchor.right + gap
        : anchor.left - box.width - gap;
    final y = anchor == null
        ? gap
        : below
        ? anchor.bottom + box.height + gap <= height
              ? anchor.bottom + gap
              : anchor.top - box.height - gap
        : anchor.top;
    menu.style.setProperty(
      '--mx',
      '${x.clamp(gap, (width - box.width - gap).clamp(gap, width))}px',
    );
    menu.style.setProperty(
      '--my',
      '${y.clamp(gap, (height - box.height - gap).clamp(gap, height))}px',
    );
  }
}

String get _document {
  final base = Uri.parse(web.document.baseURI);
  String asset(String name) => designText(base.resolve('assets/assets/$name'));
  return '''
<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
${['tokens', 'device', 'components', 'parts', 'glass'].map((file) => '<link rel="stylesheet" href="${asset('design_styles/$file.css')}">').join()}
<style>
@font-face {font-family:"Noto Sans SC";src:url("${asset('fonts/NotoSansSC-UI.ttf')}");font-display:swap}
@font-face {font-family:"Noto Serif SC";src:url("${asset('fonts/NotoSerifSC-UI.ttf')}");font-weight:700;font-display:swap}
${[400, 500, 600, 800].map((weight) => '@font-face {font-family:Archivo;src:url("${asset('fonts/Archivo-$weight.ttf')}");font-weight:$weight;font-display:swap}').join()}
html,body {width:100%;height:100%;margin:0}
body {font-size:13px;line-height:1.45}
body.device[data-d],body.device {width:100%;height:100%;border:0;border-radius:0;box-shadow:none}
button {font-family:inherit}
img.cover-photo {width:100%;height:100%;object-fit:cover;display:block}
.pane {width:100%}
.pane .content {width:100%}
.pane .content.readable {max-width:760px;align-self:center}
.pn-cur.readonly {cursor:default;background:transparent}
.daycard .cover-score {position:absolute;z-index:2;left:8px;bottom:36px;padding:3px 6px;color:var(--on-surface);background:var(--surface);border-radius:var(--chip-radius)}
.cover-tint {position:absolute;inset:0;background:var(--c-base);opacity:var(--emo-veil);pointer-events:none}
.dc-art.photo {overflow:hidden}
.empty .em-acts {display:flex;justify-content:center}
[role=button]:focus-visible, button:focus-visible {outline:2px solid var(--primary);outline-offset:2px}
.wall button.dc-go {font-family:inherit}
.chart .cl-line.s4 {stroke:var(--on-surface-var);stroke-dasharray:5 2 1 2}
.chart .cl-hit {fill:transparent;cursor:pointer}
.yearcard[role=button] {cursor:pointer}
.hl-cover > img {position:absolute;inset:0}
.heat .pend {border-style:dashed}
.heat button.cell {color:#1d2430}
.heat button.cell.pend {color:var(--on-surface)}
.heat-legend button {cursor:pointer}
.pref-toolbar {display:flex;align-items:center;justify-content:space-between;gap:8px;flex-wrap:wrap}
.pref-toolbar .iconbtn {display:inline-grid}
.search input {flex:1; min-width:0; padding:0; border:0; background:none; color:var(--on-surface); font:inherit}
.search input::placeholder {color:var(--on-surface-var); opacity:1}
.search:focus-within {outline:2px solid var(--primary); outline-offset:1px}
.search input:focus {outline:0}
.pref-content {padding-bottom:70px}
button.item,button.radio,button.swrow {width:100%; text-align:left; color:inherit; font:inherit}
button.item .it-ttl b {font:600 13px var(--font-body)}
button.swrow {border:0; background:transparent; cursor:pointer}
.seg-field>button {flex:1; padding:9px 4px; font-size:11.5px; cursor:pointer; border:0; border-right:1px solid var(--outline-var); color:var(--on-surface-var); background:transparent}
.seg-field>button:last-child {border-right:0}
.seg-field>button.on {background:var(--primary-con); color:var(--on-primary-con); font-weight:600}
.filter-tally {font-size:11px;color:var(--on-surface-var)}
.content > .list,.content > .wall {flex:0 0 auto}
.msgs p {margin:0}
.bub,.q-tx {overflow-wrap:anywhere;white-space:pre-wrap}
.foldhead {width:100%;text-align:left}
.bar-fill {display:block}
.st {font-family:inherit}
.content > .mb-wx {align-self:flex-start}
#page-overlays,#page-sidebar {display:contents}
#page-nav {display:contents}
#page-rail {display:none}
#page-context {display:none}
@media (min-width:768px) {
  #page-nav {display:none}
  #page-rail {display:contents}
  #page-context:not(:empty) {display:flex}
  #page-context .wall {grid-template-columns:repeat(2,minmax(0,1fr))}
}
.sheet-row,.dialog button,.menu-row {font-family:inherit}
.formfoot {width:100%}
textarea.input,input.input,select.input {width:100%;font-family:inherit}
textarea.input {display:block;resize:vertical}
.field .counter {align-self:flex-end;color:var(--on-surface-var);font-size:10px}
.field2 > *,.field3 > * {min-width:0}
.starsin button.sr {border:0;background:transparent;padding:3px;cursor:pointer;font-size:18px}
.device:has(.scrim) .daycard.sel {z-index:41}
@media (min-width:760px) {.wall {grid-template-columns:repeat(3,minmax(0,1fr))}}
@media (min-width:1040px) {.wall {grid-template-columns:repeat(4,minmax(0,1fr))}}
@media (max-width:400px) {.pref-toolbar .btn {padding-left:10px;padding-right:10px}}
</style></head><body class="device"><div class="app"><div id="page-rail"></div><aside id="page-context" class="pane pane-master" inert aria-hidden="true"></aside><main id="page-pane" class="pane"></main><div id="page-sidebar"></div></div><div id="page-nav"></div><div id="page-overlays"></div></body></html>''';
}
