import 'category_page.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../api/ling_client.dart';
import '../images/item_image.dart';
import '../storage/local_store.dart';

import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../design/design_page.dart';
import '../design/design_surface.dart';
import '../theme/ling_theme.dart';
import '../widgets/parts/ling_parts.dart';
import 'preference_design.dart';
import 'preference_filter.dart';
import 'preference_store.dart';

/// 喜好与礼物。两个 Tab，列表从 [PreferenceStore] 读取，新增写入后端（需求 10、11）。
class PreferencePage extends StatefulWidget {
  const PreferencePage({super.key, required this.store});

  final PreferenceStore store;

  @override
  State<PreferencePage> createState() => _PreferencePageState();
}

class _PreferencePageState extends State<PreferencePage> {
  var _gifts = false;
  var _archived = false;
  var _loading = true;
  Object? _error;
  final _preferenceFilter = PreferenceFilter();
  final _giftFilter = GiftFilter();
  late final _overlay = DesignOverlay(() {
    if (mounted) setState(() {});
  });
  bool _filterOpen = false;
  bool _moreFilters = false;
  bool _categoriesExpanded = false;
  Widget? _nativePanel;
  VoidCallback? _cancelNativePanel;
  bool _disposing = false;
  GiftItem? _giftDetail;
  String _listContext = '';
  String _query = '';
  final _preferenceScroll = ScrollController();
  final _giftScroll = ScrollController();

  bool get _wide => MediaQuery.sizeOf(context).width >= 768;

  @override
  void initState() {
    super.initState();
    if (widget.store.loaded) {
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _disposing = true;
    _cancelNativePanel?.call();
    _preferenceScroll.dispose();
    _giftScroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      await widget.store.load();
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final title = widget.store.client.perspective == 'ta'
        ? 'TA的喜好与礼物'
        : '喜好与礼物';
    _preferenceFilter.customCategories.removeWhere(
      (id) => widget.store.visibleCategories.every((item) => item.id != id),
    );
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) => useDesignSurface
          ? _design(palette)
          : Stack(
              key: const ValueKey('preference-page'),
              children: [
                Column(
                  children: [
                    LingAppBarLarge(
                      title: title,
                      actions: [
                        if (_gifts)
                          IconButton(
                            key: const ValueKey('gift-archive-toggle'),
                            tooltip: _archived ? '返回礼物清单' : '归档视图',
                            onPressed: () =>
                                setState(() => _archived = !_archived),
                            icon: Icon(
                              _archived
                                  ? Icons.arrow_back
                                  : Icons.archive_outlined,
                            ),
                          ),
                        IconButton(
                          key: const ValueKey('pref-filter'),
                          tooltip: '筛选',
                          onPressed: _openFilter,
                          icon: const Icon(Icons.filter_list),
                        ),
                        IconButton(
                          key: const ValueKey('pref-add'),
                          tooltip: _gifts ? '添加礼物' : '添加喜好',
                          onPressed: _add,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    _tabs(palette),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        key: const ValueKey('preference-search'),
                        decoration: InputDecoration(
                          hintText: _gifts ? '搜索礼物名称' : '搜索喜好名称',
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onChanged: (value) => setState(() => _query = value),
                      ),
                    ),
                    Expanded(child: _body(palette)),
                  ],
                ),
                if (_filterOpen && !_wide)
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: () => setState(() => _filterOpen = false),
                      child: ColoredBox(color: palette.scrim),
                    ),
                  ),
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    reverseDuration: const Duration(milliseconds: 210),
                    transitionBuilder: _nativePanelTransition,
                    child: !_filterOpen
                        ? const SizedBox.expand(key: ValueKey('filter-closed'))
                        : Align(
                            key: const ValueKey('filter-open'),
                            alignment: _wide
                                ? Alignment.centerRight
                                : Alignment.bottomCenter,
                            child: SizedBox(
                              width: _wide ? 350 : double.infinity,
                              height: _wide
                                  ? double.infinity
                                  : MediaQuery.sizeOf(context).height * .66,
                              child: Material(
                                key: const ValueKey('native-filter-panel'),
                                color: palette.isFrostedGlass
                                    ? const Color(0xFF101A2F)
                                    : palette.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: _wide
                                      ? BorderRadius.zero
                                      : BorderRadius.vertical(
                                          top: Radius.circular(
                                            palette.cardRadius,
                                          ),
                                        ),
                                  side: BorderSide(color: palette.outline),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: [
                                    if (!_wide)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        child: Container(
                                          width: 34,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            color: palette.outline,
                                            borderRadius:
                                                BorderRadius.circular(3),
                                          ),
                                        ),
                                      ),
                                    Expanded(child: _nativeFilterPanel()),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    reverseDuration: const Duration(milliseconds: 210),
                    transitionBuilder: _nativePanelTransition,
                    child: _nativePanel == null
                        ? const SizedBox.expand(key: ValueKey('action-closed'))
                        : Stack(
                            key: const ValueKey('action-open'),
                            children: [
                              Positioned.fill(
                                child: GestureDetector(
                                  onTap: _cancelNativePanel,
                                  child: ColoredBox(color: palette.scrim),
                                ),
                              ),
                              Align(
                                alignment: _wide
                                    ? Alignment.centerRight
                                    : Alignment.bottomCenter,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: _wide ? 350 : double.infinity,
                                    maxHeight:
                                        MediaQuery.sizeOf(context).height * .72,
                                  ),
                                  child: Material(
                                    key: const ValueKey('native-action-panel'),
                                    color: palette.isFrostedGlass
                                        ? const Color(0xFF101A2F)
                                        : palette.surface,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: _wide
                                          ? BorderRadius.zero
                                          : BorderRadius.vertical(
                                              top: Radius.circular(
                                                palette.cardRadius,
                                              ),
                                            ),
                                      side: BorderSide(color: palette.outline),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: SafeArea(
                                      top: false,
                                      child: _nativePanel!,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _nativePanelTransition(Widget child, Animation<double> animation) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        key: const ValueKey('native-panel-slide'),
        position: Tween<Offset>(begin: const Offset(0, .08), end: Offset.zero)
            .animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
        child: child,
      ),
    );
  }

  Widget _design(LingPalette palette) {
    if (_giftDetail case final gift?) return _designGiftDetail(palette, gift);
    final page = DesignPage(
      _gifts ? (_archived ? 'gift-archive' : 'gift') : 'preference',
    );
    final addLabel = _gifts ? '添加礼物' : '添加喜好';
    final searchLabel = _gifts ? '搜索礼物名称' : '搜索喜好名称';
    final search =
        '<label class="search">${designIcon('search', size: 16)}'
        '<input type="search" id="preference-search" aria-label="$searchLabel" placeholder="$searchLabel"'
        ' value="${designText(_query)}" ${page.input((query) => setState(() => _query = query))}></label>';
    final archive = !_gifts
        ? ''
        : page.iconButton(
            designIcon(_archived ? 'back' : 'archive'),
            _archived ? '返回礼物清单' : '归档视图',
            () => setState(() => _archived = !_archived),
          );
    final tabs =
        '<nav class="tabs" aria-label="喜好与礼物">'
        '${page.button('喜好', () => _switchList(false), css: '', selected: !_gifts)}'
        '${page.button('礼物', () => _switchList(true), css: '', selected: _gifts)}</nav>';
    String body;
    if (_loading) {
      body = '<p role="status">正在加载…</p>';
    } else if (_error != null) {
      body = page.empty('喜好与礼物加载失败', '请检查后端连接。', '重试', _load);
    } else if (_gifts) {
      final all = widget.store.visibleGifts(archived: _archived);
      final items = _giftFilter
          .apply(all)
          .where((item) => _nameMatches(item.name))
          .toList();
      body = _listHead(
        page,
        _archived ? '归档视图' : '按计划日期升序',
        items.length,
        _giftFilter.active,
      );
      if (items.isEmpty) {
        body += all.isEmpty
            ? page.empty(_archived ? '没有已归档的礼物' : '礼物清单还是空的', '', '添加礼物', _add)
            : page.empty(
                '没有符合条件的礼物',
                '调整筛选后再试。',
                '重置筛选',
                () => setState(() {
                  _giftFilter.reset();
                  _query = '';
                }),
                filtered: true,
              );
      } else {
        body +=
            '<div class="list">${items.map((item) => _giftMarkup(page, item)).join()}</div>';
      }
    } else {
      final all = widget.store.visiblePreferences;
      final items = _preferenceFilter
          .apply(all)
          .where((item) => _nameMatches(item.name))
          .toList();
      body = _listHead(page, '按星级降序', items.length, _preferenceFilter.active);
      if (items.isEmpty) {
        body += all.isEmpty
            ? page.empty('还没有记录喜好', '', '添加第一条喜好', _add)
            : page.empty(
                '没有符合条件的喜好',
                '调整筛选后再试。',
                '重置筛选',
                () => setState(() {
                  _preferenceFilter.reset();
                  _query = '';
                }),
                filtered: true,
              );
      } else {
        body +=
            '<div class="list">${items.map((item) => _preferenceMarkup(page, item)).join()}</div>';
      }
    }
    _listContext =
        '$tabs${designHeader(widget.store.client.perspective == 'ta' ? 'TA的喜好与礼物' : '喜好与礼物', actions: archive)}'
        '<div class="content readable pref-content">$search$body</div>';
    page.html =
        '$_listContext'
        '<button type="button" class="fab ext" ${page.action(_add)}>${designIcon('plus', size: 17)} $addLabel</button>';
    if (_filterOpen) {
      final matches =
          (_gifts
                  ? _giftFilter
                        .apply(widget.store.visibleGifts(archived: _archived))
                        .map((item) => item.name)
                  : _preferenceFilter
                        .apply(widget.store.visiblePreferences)
                        .map((item) => item.name))
              .where(_nameMatches)
              .length;
      void close() => setState(() => _filterOpen = false);
      final markup = designPreferenceFilters(
        page,
        _preferenceFilter,
        _giftFilter,
        forGifts: _gifts,
        wide: _wide,
        expanded: _moreFilters,
        categoriesExpanded: _categoriesExpanded,
        matches: matches,
        update: setState,
        toggleMore: () => setState(() => _moreFilters = !_moreFilters),
        toggleCategories: () =>
            setState(() => _categoriesExpanded = !_categoriesExpanded),
        close: close,
        reset: () =>
            setState(_gifts ? _giftFilter.reset : _preferenceFilter.reset),
      );
      page.dismiss = close;
      if (_wide) {
        page.sidebar = markup;
      } else {
        page.overlay = markup;
      }
    }
    _overlay.attach(page);
    return DesignSurface(page: page, theme: palette.theme);
  }

  bool _nameMatches(String name) =>
      name.toLowerCase().contains(_query.trim().toLowerCase());

  void _switchList(bool gifts) {
    if (gifts == _gifts) return;
    setState(() {
      _gifts = gifts;
      _query = '';
      _filterOpen = false;
    });
  }

  String _listHead(DesignPage page, String sort, int count, bool active) =>
      '<div class="listhead"><span class="lh-sort">$sort · <b class="num">$count</b> 条</span>'
      '<button type="button" class="lh-filter${active ? ' on' : ''}" ${page.action(_openFilter)}>'
      '${designIcon('filter', size: 14)}筛选</button></div>';

  String _preferenceMarkup(DesignPage page, PreferenceItem item) {
    final like = item.type == core.PreferenceType.LIKE;
    final stars = item.stars.value;
    return '<article id="pref-${designText(item.id)}" class="item" role="button" tabindex="0" ${page.action(() => _editPreference(item))} '
        '${page.action(() => _preferenceActions(item), event: 'hold')}>'
        '<div class="it-thumb ph" aria-hidden="true">${like ? '♡' : '−'}</div>'
        '<div class="it-main"><div class="it-ttl"><h4>${designText(item.name)}</h4>'
        '<span class="tag ${like ? 'like' : 'dislike'}">${like ? '喜欢' : '不喜欢'}</span></div>'
        '<div class="it-sub"><span>${designText(widget.store.categoryLabel(item))}</span>'
        '<span>${designText(_commonLabels[item.common])}</span>'
        '${item.giftAdded ? '<span class="hasgift">已加入礼物</span>' : ''}</div></div>'
        '<div class="it-end"><span class="stars" aria-label="$stars 星">${'★' * stars}<em>${'★' * (5 - stars)}</em></span>'
        '${page.iconButton(designIcon('more'), '喜好操作', () => _preferenceActions(item))}</div></article>';
  }

  String _giftMarkup(DesignPage page, GiftItem item) {
    final classes = switch (item.status) {
      core.GiftStatus.TO_BUY => 'tobuy',
      core.GiftStatus.CANCELLED || core.GiftStatus.ARCHIVED => 'cancel',
      _ => item.status.name.toLowerCase(),
    };
    final source = widget.store.preferences
        .where((entry) => entry.id == item.preferenceId && !entry.deleted)
        .firstOrNull;
    final date = item.givenDate ?? item.planDate;
    return '<article id="gift-${designText(item.id)}" class="item${item.archived ? ' arch' : ''}" role="button" tabindex="0"'
        ' ${page.action(() => setState(() => _giftDetail = item))} ${page.action(() => _giftActions(item), event: 'hold')}>'
        '<div class="it-thumb ph" aria-hidden="true">◇</div><div class="it-main">'
        '<div class="it-ttl"><h4>${designText(item.name)}</h4>'
        '<button id="gift-status-${designText(item.id)}" type="button" class="st $classes" ${page.action(() => _changeStatus(item))}>${_statusLabel(item.status)}</button></div>'
        '<div class="it-sub"><span>${designText(item.category.label)}</span><span>${designText(_levelLabels[item.level])}</span>'
        '<span>${designText(item.occasion.label)}</span>'
        '${source == null ? '' : '<span class="fromsrc">${designText(source.name)}</span>'}</div></div>'
        '<div class="it-end"><span class="prio ${item.priority.name.toLowerCase()}">${designText(_priorityLabels[item.priority])}</span>'
        '${date == null ? '' : '<span class="num sm">${designText(date)}</span>'}'
        '${page.iconButton(designIcon('more'), '礼物操作', () => _giftActions(item))}</div></article>';
  }

  Widget _designGiftDetail(LingPalette palette, GiftItem item) {
    final page = DesignPage('gift-detail-${item.id}');
    void back() => setState(() => _giftDetail = null);
    page.dismiss = back;
    final source = widget.store.preferences
        .where((entry) => entry.id == item.preferenceId && !entry.deleted)
        .firstOrNull;
    final values = [
      ('分类', item.category.label),
      ('等级', _levelLabels[item.level]!),
      ('场合', item.occasion.label),
      ('预算档', item.budget.label),
      ('计划日期', item.planDate ?? '未设置'),
      ('送出日期', item.givenDate ?? '未送出'),
    ];
    final actions =
        page.iconButton(designIcon('edit'), '编辑礼物', () => _editGift(item)) +
        page.iconButton(designIcon('more'), '礼物操作', () => _giftActions(item));
    page.html =
        '${designHeader(item.name, leading: page.iconButton(designIcon('back'), '返回', back), actions: actions)}'
        '<div class="content readable"><section class="card"><div class="gf-head"><div class="gf-tx">'
        '<h3>${designText(item.name)}</h3><div class="gf-tags">'
        '<span class="st ${designGiftStatusClass(item.status)}">${_statusLabel(item.status)}</span>'
        '<span class="prio ${item.priority.name.toLowerCase()}">${_priorityLabels[item.priority]}</span></div></div>'
        '<div class="it-thumb ph lg">${designIcon('gift', size: 24)}</div></div>'
        '<div class="statgrid">${values.map((value) => '<div class="statcell"><i>${value.$1}</i><b>${designText(value.$2)}</b></div>').join()}</div>'
        '${item.note.isEmpty ? '' : '<p class="readonly">${designText(item.note)}</p>'}</section>'
        '<section class="card"><h2 class="sec-ttl">来源喜好</h2>'
        '${source == null ? '<p class="readonly">${item.preferenceId == null && !item.sourceDeleted ? '无关联喜好' : '来源喜好已删除'}</p>' : '<div class="item"><span class="it-ico">${designIcon('link')}</span><div class="it-main"><div class="it-ttl"><h4>${designText(source.name)}</h4></div>'
                  '<div class="it-sub">${designText(source.category.label)} · ${source.stars.value} 星</div></div>'
                  '${page.button('查看', () => _editPreference(source), css: 'btn sm')}</div>'}</section>'
        '<div class="btn-row">${page.button('编辑', () => _editGift(item))}'
        '<span id="gift-status-${designText(item.id)}">${page.button('状态', () => _changeStatus(item), css: 'btn fill')}</span></div></div>';
    _overlay.attach(page);
    return DesignSurface(page: page, theme: palette.theme);
  }

  Widget _tabs(LingPalette palette) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _tab(palette, '喜好', !_gifts, () => _switchList(false)),
          const SizedBox(width: 24),
          _tab(palette, '礼物', _gifts, () => _switchList(true)),
        ],
      ),
    );
  }

  Widget _tab(
    LingPalette palette,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return InkWell(
      key: ValueKey('pref-tab-$label'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? palette.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.onSurface : palette.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _body(LingPalette palette) {
    if (_loading)
      return const Center(
        child: CircularProgressIndicator(key: ValueKey('pref-loading')),
      );
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '喜好与礼物加载失败',
              key: const ValueKey('pref-error'),
              style: TextStyle(color: palette.onSurface),
            ),
            TextButton(onPressed: _load, child: const Text('重试')),
          ],
        ),
      );
    }
    return _gifts ? _giftList(palette) : _preferenceList(palette);
  }

  Widget _preferenceList(LingPalette palette) {
    final items = _preferenceFilter
        .apply(widget.store.visiblePreferences)
        .where((item) => _nameMatches(item.name))
        .toList();
    if (widget.store.visiblePreferences.isEmpty) {
      return _empty(
        palette,
        '还没有记录喜好',
        '记下 TA 喜欢和不喜欢的东西，挑礼物的时候就有参考了',
        '添加第一条喜好',
        key: 'pref-empty',
      );
    }
    if (items.isEmpty)
      return _noMatch(
        palette,
        '没有符合条件的喜好',
        () => setState(() {
          _preferenceFilter.reset();
          _query = '';
        }),
      );
    return ListView(
      key: const PageStorageKey('preference-list'),
      controller: _preferenceScroll,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 90),
      children: [
        _nativeListHead(palette, '喜好记录', items.length),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              key: ValueKey('preference-item-card-${item.id}'),
              color: palette.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(palette.cardRadius),
                side: BorderSide(color: palette.outline),
              ),
              child: InkWell(
                key: ValueKey('pref-${item.id}'),
                onTap: () => _editPreference(item),
                onLongPress: () => _preferenceActions(item),
                borderRadius: BorderRadius.circular(palette.cardRadius),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ItemImage(
                        client: widget.store.client,
                        entity: 'PREFERENCE_ITEM',
                        itemId: item.id,
                        imageId: item.imageId,
                        pending: item.imagePending,
                        revision: item.updatedAt,
                        size: 42,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: palette.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  item.type == core.PreferenceType.LIKE
                                      ? '喜欢'
                                      : '不喜欢',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: item.type == core.PreferenceType.LIKE
                                        ? const Color(0xffdf6685)
                                        : palette.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${widget.store.categoryLabel(item)} · ${_commonLabels[item.common]}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          Text(
                            '★' * item.stars.value,
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.primary,
                            ),
                          ),
                          SizedBox(
                            height: 28,
                            child: IconButton(
                              tooltip: '喜好操作',
                              padding: EdgeInsets.zero,
                              onPressed: () => _preferenceActions(item),
                              icon: const Icon(Icons.more_horiz, size: 19),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _nativeListHead(LingPalette palette, String label, int count) =>
      Padding(
        key: const ValueKey('preference-list-head'),
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Text(
              '$label  $count  条',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: palette.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Divider(color: palette.outline)),
          ],
        ),
      );

  Widget _giftList(LingPalette palette) {
    final all = widget.store.visibleGifts(archived: _archived);
    final items = _giftFilter
        .apply(all)
        .where((item) => _nameMatches(item.name))
        .toList();
    return Column(
      children: [
        Expanded(
          child: all.isEmpty
              ? _empty(
                  palette,
                  _archived ? '没有已归档的礼物' : '礼物清单还是空的',
                  _archived ? '' : '把想送的东西记下来，到了日子就不会手忙脚乱',
                  '添加第一个礼物',
                  key: _archived ? 'gift-archive-empty' : 'gift-empty',
                )
              : items.isEmpty
              ? _noMatch(
                  palette,
                  '没有符合条件的礼物',
                  () => setState(() {
                    _giftFilter.reset();
                    _query = '';
                  }),
                )
              : ListView(
                  key: PageStorageKey(
                    'gift-list-${_archived ? 'archive' : 'active'}',
                  ),
                  controller: _giftScroll,
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 90),
                  children: [
                    _nativeListHead(
                      palette,
                      _archived ? '归档视图' : '按计划日期升序',
                      items.length,
                    ),
                    for (final item in items) _giftListItem(palette, item),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _giftListItem(LingPalette palette, GiftItem item) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      key: ValueKey('gift-item-card-${item.id}'),
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.cardRadius),
        side: BorderSide(color: palette.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('gift-${item.id}'),
        onTap: () => _openGiftDetail(item),
        onLongPress: () => _giftActions(item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: [
              ItemImage(
                client: widget.store.client,
                entity: 'GIFT_ITEM',
                itemId: item.id,
                imageId: item.imageId,
                pending: item.imagePending,
                revision: item.updatedAt,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: palette.onSurface,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${item.category.label} · ${_levelLabels[item.level]}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_statusLabel(item.status)}${item.givenDate == null ? '' : ' · ${item.givenDate}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: palette.primary),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '礼物操作',
                onPressed: () => _giftActions(item),
                icon: const Icon(Icons.more_horiz),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _openGiftDetail(GiftItem item) async {
    final palette = LingTheme.of(context).palette;
    final source = widget.store.preferences
        .where((entry) => entry.id == item.preferenceId && !entry.deleted)
        .firstOrNull;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (routeContext) => Scaffold(
          key: const ValueKey('gift-detail-page'),
          backgroundColor: palette.background,
          appBar: AppBar(
            title: Text(item.name),
            backgroundColor: palette.surface,
            actions: [
              IconButton(
                tooltip: '礼物操作',
                onPressed: () => _giftActions(item, routeContext: routeContext),
                icon: const Icon(Icons.more_horiz),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(
                item.name,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: palette.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${_statusLabel(item.status)} · ${_priorityLabels[item.priority]}优先级',
                style: TextStyle(color: palette.primary),
              ),
              const SizedBox(height: 18),
              for (final entry in [
                ('分类', item.category.label),
                ('等级', _levelLabels[item.level]!),
                ('场合', item.occasion.label),
                ('预算档', item.budget.label),
                ('计划日期', item.planDate ?? '未设置'),
                ('送出日期', item.givenDate ?? '未送出'),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 90,
                        child: Text(
                          entry.$1,
                          style: TextStyle(color: palette.onSurfaceVariant),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          entry.$2,
                          style: TextStyle(color: palette.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              if (item.note.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(item.note, style: TextStyle(color: palette.onSurface)),
              ],
              const SizedBox(height: 22),
              Divider(color: palette.outline),
              Text(
                '来源喜好',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              if (source == null)
                Text(
                  item.sourceDeleted ? '来源喜好已删除' : '无关联喜好',
                  style: TextStyle(color: palette.onSurfaceVariant),
                )
              else
                ListTile(
                  title: Text(source.name),
                  subtitle: Text(
                    '${source.category.label} · ${source.stars.value} 星',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _editPreference(source),
                ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('gift-detail-edit'),
                      onPressed: () => _editGift(item),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('编辑'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () =>
                          _changeStatus(item, routeContext: routeContext),
                      child: const Text('状态'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(
    LingPalette palette,
    String title,
    String detail,
    String action, {
    required String key,
  }) {
    return Center(
      key: ValueKey(key),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: TextStyle(color: palette.onSurface, fontSize: 16)),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              detail,
              style: TextStyle(color: palette.onSurfaceVariant, fontSize: 13),
            ),
          ],
          TextButton(onPressed: _add, child: Text(action)),
        ],
      ),
    );
  }

  Widget _noMatch(LingPalette palette, String title, VoidCallback reset) {
    return Center(
      key: const ValueKey('filter-no-match'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: TextStyle(color: palette.onSurface)),
          Text(
            '试着减少筛选条件',
            style: TextStyle(color: palette.onSurfaceVariant, fontSize: 13),
          ),
          TextButton(
            key: const ValueKey('filter-reset'),
            onPressed: reset,
            child: const Text('重置筛选'),
          ),
        ],
      ),
    );
  }

  void _openFilter() => setState(() {
    _filterOpen = !_filterOpen;
    _moreFilters = false;
    _categoriesExpanded = false;
  });

  Widget _nativeFilterPanel() {
    final context = this.context;
    void update(VoidCallback change) => setState(change);

    Widget choices<T>(
      String title,
      List<T> values,
      Set<T> selected,
      String Function(T) label,
    ) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: LingTheme.of(context).palette.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final value in values)
                FilterChip(
                  key: value == core.PreferenceType.LIKE
                      ? const ValueKey('filter-like')
                      : null,
                  label: Text(label(value)),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                  visualDensity: const VisualDensity(
                    horizontal: -3,
                    vertical: -3,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  showCheckmark: false,
                  selectedColor: LingTheme.of(context).palette.primary,
                  backgroundColor: LingTheme.of(context).palette.surface,
                  side: BorderSide(
                    color: LingTheme.of(context).palette.outline,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 11,
                    color: selected.contains(value)
                        ? LingTheme.of(context).palette.onPrimary
                        : LingTheme.of(context).palette.onSurface,
                  ),
                  selected: selected.contains(value),
                  onSelected: (checked) => update(
                    () =>
                        checked ? selected.add(value) : selected.remove(value),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    Widget toggle(
      String key,
      String title,
      bool selected,
      VoidCallback change,
    ) => CheckboxListTile(
      key: ValueKey(key),
      title: Text(title),
      value: selected,
      onChanged: (_) => update(change),
    );
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '筛选',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                if (_wide)
                  IconButton(
                    key: const ValueKey('filter-close'),
                    tooltip: '收起筛选',
                    onPressed: () => setState(() => _filterOpen = false),
                    icon: const Icon(Icons.close),
                  ),
                TextButton(
                  key: const ValueKey('filter-clear'),
                  onPressed: () => update(() {
                    _preferenceFilter.reset();
                    _giftFilter.reset();
                  }),
                  child: const Text('重置筛选'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('filter-sheet'),
              children: [
                if (!_gifts) ...[
                  choices(
                    '类型',
                    core.PreferenceType.values,
                    _preferenceFilter.types,
                    (v) => v == core.PreferenceType.LIKE ? '喜欢' : '不喜欢',
                  ),
                  choices(
                    '分类',
                    core.PreferenceCategory.values,
                    _preferenceFilter.categories,
                    (v) => v.label,
                  ),
                  choices(
                    '星级',
                    core.StarLevel.values,
                    _preferenceFilter.stars,
                    (v) => '${v.value} 星',
                  ),
                  TextButton.icon(
                    key: const ValueKey('filter-more'),
                    onPressed: () => update(() => _moreFilters = !_moreFilters),
                    icon: Icon(
                      _moreFilters ? Icons.expand_less : Icons.chevron_right,
                    ),
                    label: Text(_moreFilters ? '收起筛选' : '更多筛选（3 项）'),
                  ),
                  if (_moreFilters) ...[
                    choices(
                      '共同喜好状态',
                      core.CommonPreferenceStatus.values,
                      _preferenceFilter.commons,
                      (v) => _commonLabels[v]!,
                    ),
                    choices(
                      '自定义分类',
                      widget.store.visibleCategories.map((v) => v.id).toList(),
                      _preferenceFilter.customCategories,
                      (id) => widget.store.visibleCategories
                          .firstWhere((v) => v.id == id)
                          .name,
                    ),
                    toggle(
                      'filter-gift-added',
                      '已加入礼物',
                      _preferenceFilter.giftAdded == true,
                      () => _preferenceFilter.giftAdded =
                          _preferenceFilter.giftAdded == true ? null : true,
                    ),
                    toggle(
                      'filter-image',
                      '有图片',
                      _preferenceFilter.hasImage == true,
                      () => _preferenceFilter.hasImage =
                          _preferenceFilter.hasImage == true ? null : true,
                    ),
                  ],
                ] else ...[
                  choices(
                    '状态',
                    core.GiftStatus.values,
                    _giftFilter.statuses,
                    _statusLabel,
                  ),
                  choices(
                    '分类',
                    core.GiftCategory.values,
                    _giftFilter.categories,
                    (v) => v.label,
                  ),
                  choices(
                    '优先级',
                    core.Priority.values,
                    _giftFilter.priorities,
                    (v) => _priorityLabels[v]!,
                  ),
                  TextButton.icon(
                    key: const ValueKey('filter-more'),
                    onPressed: () => update(() => _moreFilters = !_moreFilters),
                    icon: Icon(
                      _moreFilters ? Icons.expand_less : Icons.chevron_right,
                    ),
                    label: Text(_moreFilters ? '收起筛选' : '更多筛选（4 项）'),
                  ),
                  if (_moreFilters) ...[
                    choices(
                      '等级',
                      core.GiftLevel.values,
                      _giftFilter.levels,
                      (v) => _levelLabels[v]!,
                    ),
                    choices(
                      '场合',
                      core.GiftOccasion.values,
                      _giftFilter.occasions,
                      (v) => v.label,
                    ),
                    choices(
                      '预算档',
                      core.BudgetRange.values,
                      _giftFilter.budgets,
                      (v) => v.label,
                    ),
                    toggle(
                      'filter-linked',
                      '有来源喜好',
                      _giftFilter.linked == true,
                      () => _giftFilter.linked = _giftFilter.linked == true
                          ? null
                          : true,
                    ),
                  ],
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('filter-results'),
                onPressed: () => setState(() => _filterOpen = false),
                child: KeyedSubtree(
                  key: const ValueKey('filter-done'),
                  child: Text(
                    '查看 ${_gifts ? _giftFilter.apply(widget.store.visibleGifts(archived: _archived)).where((item) => _nameMatches(item.name)).length : _preferenceFilter.apply(widget.store.visiblePreferences).where((item) => _nameMatches(item.name)).length} 条结果',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _add() async {
    if (_gifts) {
      final draft = await _askGift();
      if (draft == null || !mounted) return;
      widget.store.gifts.add(draft);
      await widget.store.saveGift(draft);
    } else {
      final draft = await _askPreference();
      if (draft == null || !mounted) return;
      widget.store.preferences.add(draft);
      await widget.store.savePreference(draft);
    }
    if (mounted) setState(() {});
  }

  Future<void> _editPreference(PreferenceItem item) async {
    final draft = await _askPreference(existing: item);
    if (draft == null || !mounted) return;
    final index = widget.store.preferences.indexWhere(
      (current) => current.id == item.id,
    );
    if (index >= 0) widget.store.preferences[index] = draft;
    await widget.store.savePreference(draft);
    if (mounted) setState(() {});
  }

  Future<void> _editGift(GiftItem item) async {
    final draft = await _askGift(existing: item);
    if (draft == null || !mounted) return;
    final index = widget.store.gifts.indexWhere(
      (current) => current.id == item.id,
    );
    if (index >= 0) widget.store.gifts[index] = draft;
    await widget.store.saveGift(draft);
    if (mounted) setState(() {});
  }

  Future<PreferenceItem?> _askPreference({PreferenceItem? existing}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final draft =
        existing ??
        PreferenceItem(id: widget.store.newId(), name: '', updatedAt: now);
    final editor = _PreferenceEditor(
      item: draft,
      title: existing == null ? '添加喜好' : '编辑喜好',
      formContext: _listContext,
      client: widget.store.client,
      store: widget.store,
      navigation: DesignNavigation.maybeOf(context),
    );
    if (useDesignSurface)
      return Navigator.of(context)
          .push<PreferenceItem>(MaterialPageRoute(builder: (_) => editor));
    return Navigator.of(context)
        .push<PreferenceItem>(MaterialPageRoute(builder: (_) => editor));
  }

  Future<GiftItem?> _askGift({GiftItem? existing, String? title}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final draft =
        existing ??
        GiftItem(id: widget.store.newId(), name: '', updatedAt: now);
    final editor = _GiftEditor(
      item: draft,
      title: title ?? (existing == null ? '添加礼物' : '编辑礼物'),
      preferences: widget.store.visiblePreferences
          .where((item) => item.type == core.PreferenceType.LIKE)
          .toList(),
      formContext: _listContext,
      client: widget.store.client,
      navigation: DesignNavigation.maybeOf(context),
    );
    if (useDesignSurface)
      return Navigator.of(context)
          .push<GiftItem>(MaterialPageRoute(builder: (_) => editor));
    return Navigator.of(context)
        .push<GiftItem>(MaterialPageRoute(builder: (_) => editor));
  }

  Future<T?> _showNativePanel<T>(
    Widget Function(ValueChanged<T?> close) builder, {
    BuildContext? routeContext,
  }) {
    if (routeContext != null) {
      return showModalBottomSheet<T>(
        context: routeContext,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: builder((value) => Navigator.of(sheetContext).pop(value)),
        ),
      );
    }
    _cancelNativePanel?.call();
    final result = Completer<T?>();
    void close(T? value) {
      if (result.isCompleted) return;
      result.complete(value);
      _cancelNativePanel = null;
      if (mounted && !_disposing) setState(() => _nativePanel = null);
    }

    setState(() {
      _filterOpen = false;
      _cancelNativePanel = () => close(null);
      _nativePanel = builder(close);
    });
    return result.future;
  }

  Widget _nativeActionList(
    String title,
    String key,
    ValueChanged<String?> close,
    List<(String, String, IconData)> actions,
  ) => Column(
    key: ValueKey(key),
    mainAxisSize: MainAxisSize.min,
    children: [
      if (!_wide) const SizedBox(height: 8),
      ListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: _wide
            ? IconButton(
                tooltip: '关闭',
                onPressed: () => close(null),
                icon: const Icon(Icons.close),
              )
            : null,
      ),
      for (final (value, label, icon) in actions)
        ListTile(
          key: ValueKey('${key.replaceFirst('actions', 'action')}-$value'),
          leading: Icon(icon),
          title: Text(label),
          onTap: () => close(value),
        ),
      if (!_wide)
        TextButton(onPressed: () => close(null), child: const Text('取消')),
    ],
  );

  Future<void> _preferenceActions(PreferenceItem item) async {
    final action = useDesignSurface
        ? await _overlay.show<String>(
            (page, close) => designActionPanel(
              page,
              title: item.name,
              anchor: 'pref-${item.id}',
              wide: _wide,
              close: close,
              items: [
                (
                  value: 'edit',
                  label: '编辑',
                  icon: 'edit',
                  detail: null,
                  danger: false,
                ),
                if (item.type == core.PreferenceType.LIKE)
                  (
                    value: 'gift',
                    label: '加入礼物清单',
                    icon: 'gift',
                    detail: null,
                    danger: false,
                  ),
                (
                  value: 'delete',
                  label: '删除',
                  icon: 'trash',
                  detail: null,
                  danger: true,
                ),
              ],
            ),
          )
        : await _showNativePanel<String>(
            (close) => _nativeActionList(item.name, 'pref-actions', close, [
              ('edit', '编辑', Icons.edit_outlined),
              if (item.type == core.PreferenceType.LIKE)
                ('gift', '加入礼物清单', Icons.card_giftcard_outlined),
              ('delete', '删除', Icons.delete_outline),
            ]),
          );
    if (!mounted || action == null) return;
    if (action == 'edit') return _editPreference(item);
    if (action == 'delete') return _deletePreference(item);
    if (action == 'gift') return _giftFromPreference(item);
  }

  Future<void> _deletePreference(PreferenceItem item) async {
    final confirmed = await _confirm(
      item.name,
      notes: const ['已关联的礼物会保留，来源标记为已删除'],
    );
    if (confirmed != true || !mounted) return;
    item.deleted = true;
    item.updatedAt = DateTime.now().millisecondsSinceEpoch;
    for (final gift in widget.store.gifts) {
      if (gift.preferenceId == item.id) {
        gift.preferenceId = null;
        gift.sourceDeleted = true;
        gift.updatedAt = item.updatedAt;
        await widget.store.saveGift(gift);
      }
    }
    await widget.store.savePreference(item);
    if (mounted) setState(() {});
  }

  Future<void> _giftFromPreference(PreferenceItem item) async {
    if (item.type != core.PreferenceType.LIKE) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final draft = GiftItem(
      id: widget.store.newId(),
      name: item.name,
      preferenceId: item.id,
      updatedAt: now,
    );
    final saved = await _askGift(existing: draft, title: '加入礼物清单');
    if (saved == null || !mounted) return;
    widget.store.gifts.add(saved);
    await widget.store.saveGift(saved);
    item.giftAdded = true;
    item.updatedAt = now;
    await widget.store.savePreference(item);
    if (!mounted) return;
    setState(() {
      _giftFilter.reset();
      _gifts = true;
    });
  }

  Future<void> _giftActions(GiftItem item, {BuildContext? routeContext}) async {
    final action = useDesignSurface
        ? await _overlay.show<String>(
            (page, close) => designActionPanel(
              page,
              title: item.name,
              anchor: _giftDetail == null
                  ? 'gift-${item.id}'
                  : 'gift-status-${item.id}',
              wide: _wide,
              close: close,
              items: const [
                (
                  value: 'edit',
                  label: '编辑',
                  icon: 'edit',
                  detail: null,
                  danger: false,
                ),
                (
                  value: 'status',
                  label: '更改状态',
                  icon: 'clock',
                  detail: null,
                  danger: false,
                ),
                (
                  value: 'delete',
                  label: '删除',
                  icon: 'trash',
                  detail: null,
                  danger: true,
                ),
              ],
            ),
          )
        : await _showNativePanel<String>(
            (close) =>
                _nativeActionList(item.name, 'gift-actions', close, const [
                  ('edit', '编辑', Icons.edit_outlined),
                  ('status', '更改状态', Icons.schedule_outlined),
                  ('delete', '删除', Icons.delete_outline),
                ]),
            routeContext: routeContext,
          );
    if (!mounted ||
        action == null ||
        (routeContext != null && !routeContext.mounted))
      return;
    if (action == 'edit') return _editGift(item);
    if (action == 'status')
      return _changeStatus(item, routeContext: routeContext);
    if (action == 'delete') return _deleteGift(item);
  }

  Future<void> _changeStatus(
    GiftItem item, {
    BuildContext? routeContext,
  }) async {
    final palette = LingTheme.of(context).palette;
    final status = useDesignSurface
        ? await _overlay.show<core.GiftStatus>(
            (page, close) => designGiftStatusPanel(
              page,
              item.name,
              item.status,
              'gift-status-${item.id}',
              _wide,
              close,
            ),
          )
        : await _showNativePanel<core.GiftStatus>(
            (close) => ListView(
              key: const ValueKey('gift-status-sheet'),
              shrinkWrap: true,
              children: [
                if (!_wide)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Container(
                        width: 34,
                        height: 4,
                        color: palette.outline,
                      ),
                    ),
                  ),
                ListTile(
                  title: Text(
                    '${item.name} · 状态',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('当前 ${_statusLabel(item.status)}'),
                  trailing: IconButton(
                    tooltip: '关闭',
                    onPressed: () => close(null),
                    icon: const Icon(Icons.close),
                  ),
                ),
                for (final value in core.GiftStatus.values)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 2),
                    child: Material(
                      key: ValueKey('gift-status-${value.name}'),
                      color: value == item.status
                          ? palette.surfaceContainerHigh
                          : palette.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                        side: value == item.status
                            ? BorderSide(color: palette.outline)
                            : BorderSide.none,
                      ),
                      child: InkWell(
                        onTap: () => close(value),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: switch (value) {
                                    core.GiftStatus.IDEA => const Color(
                                      0xFFD7E4FF,
                                    ),
                                    core.GiftStatus.TO_BUY => const Color(
                                      0xFFFDE7A5,
                                    ),
                                    core.GiftStatus.BOUGHT => const Color(
                                      0xFF91DAEA,
                                    ),
                                    core.GiftStatus.GIVEN => const Color(
                                      0xFFA6E9C5,
                                    ),
                                    core.GiftStatus.RECEIVED => const Color(
                                      0xFFDAC6F4,
                                    ),
                                    _ => const Color(0xFFBFC6CE),
                                  },
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  child: Text(
                                    _statusLabel(value),
                                    style: const TextStyle(
                                      color: Color(0xFF102032),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (value == item.status)
                                const Text('当前', style: TextStyle(fontSize: 11))
                              else if (value == core.GiftStatus.GIVEN ||
                                  value == core.GiftStatus.RECEIVED)
                                const Text(
                                  '自动写入送出日期',
                                  style: TextStyle(fontSize: 11),
                                )
                              else if (value == core.GiftStatus.CANCELLED ||
                                  value == core.GiftStatus.ARCHIVED)
                                const Text(
                                  '从主列表移除',
                                  style: TextStyle(fontSize: 11),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const ListTile(
                  title: Text('已送出与已收到'),
                  subtitle: Text('已送出：已寄出或交付，尚未确认收到\n已收到：TA已确认收到'),
                ),
              ],
            ),
            routeContext: routeContext,
          );
    if (status == null || !mounted) return;
    item.status = status;
    final today = DateTime.now();
    final stamp =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    if (status == core.GiftStatus.GIVEN ||
        (status == core.GiftStatus.RECEIVED && item.givenDate == null)) {
      item.givenDate = stamp;
    }
    item.updatedAt = DateTime.now().millisecondsSinceEpoch;
    await widget.store.saveGift(item);
    if (mounted) setState(() {});
  }

  Future<void> _deleteGift(GiftItem item) async {
    final confirmed = await _confirm(item.name);
    if (confirmed != true || !mounted) return;
    item.deleted = true;
    item.updatedAt = DateTime.now().millisecondsSinceEpoch;
    await widget.store.saveGift(item);
    final source = item.preferenceId;
    if (source != null &&
        widget.store.gifts.every(
          (gift) => gift.deleted || gift.preferenceId != source,
        )) {
      for (final preference in widget.store.preferences) {
        if (preference.id == source) {
          preference.giftAdded = false;
          preference.updatedAt = item.updatedAt;
          await widget.store.savePreference(preference);
        }
      }
    }
    if (mounted)
      setState(() {
        if (_giftDetail?.id == item.id) _giftDetail = null;
      });
  }

  Future<bool?> _confirm(String name, {List<String> notes = const []}) {
    if (useDesignSurface)
      return _overlay.show<bool>(
        (page, close) => designConfirmation(
          page,
          title: '删除「$name」',
          message: '删除后不可恢复。',
          notes: notes,
          onCancel: () => close(false),
          onConfirm: () => close(true),
        ),
      );
    return showLingDialog<bool>(
      context: context,
      builder: (dialogContext) => LingStyledDialog(
        key: const ValueKey('delete-dialog'),
        content: Text('删除后不可恢复，确认删除「$name」？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const ValueKey('delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  String _statusLabel(core.GiftStatus status) => switch (status) {
    core.GiftStatus.IDEA => '想法',
    core.GiftStatus.TO_BUY => '待购买',
    core.GiftStatus.BOUGHT => '已购买',
    core.GiftStatus.GIVEN => '已送出',
    core.GiftStatus.RECEIVED => '已收到',
    core.GiftStatus.CANCELLED => '已取消',
    core.GiftStatus.ARCHIVED => '已归档',
  };
}

const _commonLabels = {
  core.CommonPreferenceStatus.COMMON_LIKE: '共同喜欢',
  core.CommonPreferenceStatus.COMMON_DISLIKE: '共同不喜欢',
  core.CommonPreferenceStatus.CONFLICT: 'TA 喜欢我不喜欢',
  core.CommonPreferenceStatus.PENDING: '待确认',
  core.CommonPreferenceStatus.INDEPENDENT: '独立喜好',
};

const _levelLabels = {
  core.GiftLevel.SMALL: '小',
  core.GiftLevel.MEDIUM: '中',
  core.GiftLevel.LARGE: '大',
  core.GiftLevel.MAJOR: '重大',
};

const _priorityLabels = {
  core.Priority.LOW: '低',
  core.Priority.MEDIUM: '中',
  core.Priority.HIGH: '高',
};

String _giftStatusLabel(core.GiftStatus status) => switch (status) {
  core.GiftStatus.IDEA => '想法',
  core.GiftStatus.TO_BUY => '待购买',
  core.GiftStatus.BOUGHT => '已购买',
  core.GiftStatus.GIVEN => '已送出',
  core.GiftStatus.RECEIVED => '已收到',
  core.GiftStatus.CANCELLED => '已取消',
  core.GiftStatus.ARCHIVED => '已归档',
};

Widget _nativeEditorPage({
  required Key key,
  required String title,
  required Widget content,
  required List<Widget> actions,
}) {
  return Builder(
    builder: (context) {
      final palette = LingTheme.of(context).palette;
      return LingWallpaper(
        child: Scaffold(
          key: key,
          backgroundColor: palette.pageBackground,
          appBar: AppBar(
            title: Text(title),
            backgroundColor: palette.pageBackground,
            foregroundColor: palette.onSurface,
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: content,
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
              decoration: BoxDecoration(
                color: palette.navBackground,
                border: Border(top: BorderSide(color: palette.outline)),
              ),
              child: Row(
                children: [
                  for (final action in actions)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: action,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

Widget _nativeFormField(String label, Widget child) => Padding(
  padding: const EdgeInsets.only(bottom: 15),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 7),
      child,
    ],
  ),
);

/// 喜好编辑。名称为空时保存置灰，点击置灰按钮显示红色提示（需求 10.3）。
Widget _designEditor(
  BuildContext context,
  DesignPage page,
  String title,
  String body,
  VoidCallback? save,
  String formContext,
  DesignNavigation? navigation,
) {
  void cancel() => Navigator.of(context).pop();
  page.dismiss = cancel;
  page.formContext = formContext;
  page.html =
      '${designHeader(title, large: false, leading: page.iconButton(designIcon('back'), '返回', cancel))}'
      '<div class="content readable">$body</div>${designFormFoot(page, cancel, save)}';
  final surface = DesignSurface(
    page: page,
    theme: LingTheme.of(context).palette.theme,
  );
  return Scaffold(
    body: navigation == null
        ? surface
        : DesignNavigation(
            selected: navigation.selected,
            onSelect: (index) {
              Navigator.of(context).pop();
              navigation.onSelect(index);
            },
            child: surface,
          ),
  );
}

Future<({Uint8List? bytes, String? error})> _chooseDesignImage() async {
  try {
    final result = await DeviceStorage.channel.invokeMapMethod<String, dynamic>(
      'pickImage',
    );
    return (bytes: result?['bytes'] as Uint8List?, error: null);
  } on PlatformException catch (error) {
    return (bytes: null, error: error.message ?? '图片处理失败，请重试');
  } on MissingPluginException {
    return (bytes: null, error: '当前设备不支持选图');
  }
}

class _PreferenceEditor extends StatefulWidget {
  const _PreferenceEditor({
    required this.store,
    required this.item,
    required this.title,
    required this.formContext,
    required this.client,
    this.navigation,
  });

  final PreferenceStore store;
  final PreferenceItem item;
  final String title;
  final String formContext;
  final LingClient client;
  final DesignNavigation? navigation;

  @override
  State<_PreferenceEditor> createState() => _PreferenceEditorState();
}

class _PreferenceEditorState extends State<_PreferenceEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.item.name,
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.item.note,
  );
  var _missing = false;
  Uint8List? _pendingImage;
  Uint8List? _existingImage;
  bool _clearImage = false;
  String? _imageError;
  late String? _customCategoryId = widget.item.customCategoryId;
  late core.PreferenceType _type = widget.item.type;
  late core.PreferenceCategory _category = widget.item.category;
  late core.StarLevel _stars = widget.item.stars;
  late core.CommonPreferenceStatus _common = widget.item.common;

  @override
  void initState() {
    super.initState();
    _loadExistingImage();
  }

  Future<void> _loadExistingImage() async {
    if (widget.item.imageId == null) return;
    try {
      final image = await widget.client.itemImageBytes(
        'PREFERENCE_ITEM',
        widget.item.id,
        widget.item.imageId,
      );
      if (mounted) setState(() => _existingImage = image);
    } catch (_) {
      // Existing image failure must not block editing other fields.
    }
  }

  Future<void> _pickImage() async {
    final result = await _chooseDesignImage();
    if (!mounted) return;
    setState(() {
      _imageError = result.error;
      if (result.bytes != null) {
        _pendingImage = result.bytes;
        _clearImage = false;
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      setState(() => _missing = true);
      return;
    }
    if (_note.text.length > 200) return;
    final item = widget.item;
    item.pendingImage = _pendingImage;
    item.clearImage = _clearImage;
    item.removedImageId = _clearImage ? item.imageId : null;
    if (_clearImage) {
      item.imageId = null;
      item.hasImage = false;
    }

    item
      ..name = _name.text.trim()
      ..note = _note.text.trim()
      ..customCategoryId = _customCategoryId
      ..type = _type
      ..category = _category
      ..stars = _stars
      ..common = _common
      ..updatedAt = DateTime.now().millisecondsSinceEpoch;
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    if (useDesignSurface) return _design(context);
    return KeyedSubtree(
      key: const ValueKey('pref-editor-page'),
      child: _nativeEditorPage(
        key: const ValueKey('pref-editor'),
        title: widget.title,
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _nativeFormField(
                '名称 *',
                TextField(
                  key: const ValueKey('name-field'),
                  controller: _name,
                  autofocus: false,
                  decoration: InputDecoration(
                    hintText: '例如：草莓蛋糕',
                    filled: true,
                    errorText: _missing ? '请填写喜好名称' : null,
                  ),
                  onChanged: (_) {
                    if (_missing && _name.text.trim().isNotEmpty)
                      setState(() => _missing = false);
                  },
                ),
              ),
              _nativeFormField(
                '类型',
                Container(
                  key: const ValueKey('pref-type'),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: LingTheme.of(context).palette.outline,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      for (final type in core.PreferenceType.values)
                        Expanded(
                          child: TextButton(
                            key: ValueKey(
                              'pref-type-${type == core.PreferenceType.LIKE ? 'like' : 'dislike'}',
                            ),
                            style: TextButton.styleFrom(
                              backgroundColor: _type == type
                                  ? LingTheme.of(context)
                                        .palette
                                        .primaryContainer
                                  : Colors.transparent,
                            ),
                            onPressed: () => setState(() => _type = type),
                            child: Text(
                              type == core.PreferenceType.LIKE ? '喜欢' : '不喜欢',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _nativeFormField(
                      '分类',
                      Row(
                        children: [
                          Expanded(
                            child: LingSelect<String>(
                              key: const ValueKey('pref-category'),
                              value: _customCategoryId == null
                                  ? _category.name
                                  : 'custom:$_customCategoryId',
                              items: [
                                for (final category
                                    in core.PreferenceCategory.values)
                                  DropdownMenuItem(
                                    value: category.name,
                                    child: Text(category.label),
                                  ),
                                for (final category
                                    in widget.store.visibleCategories)
                                  DropdownMenuItem(
                                    value: 'custom:${category.id}',
                                    child: Text(
                                      category.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (value) => setState(() {
                                if (value?.startsWith('custom:') == true) {
                                  _customCategoryId = value!.substring(7);
                                  _category = core.PreferenceCategory.OTHER;
                                } else {
                                  _customCategoryId = null;
                                  _category =
                                      core.enumByName(
                                        core.PreferenceCategory.values,
                                        value,
                                      ) ??
                                      core.PreferenceCategory.OTHER;
                                }
                              }),
                            ),
                          ),
                          IconButton(
                            tooltip: '分类管理 / 新增分类',
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 40,
                            ),
                            icon: const Icon(Icons.add, size: 18),
                            onPressed: () async {
                              final selected = await Navigator.of(context)
                                  .push<String>(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          CategoryPage(store: widget.store),
                                    ),
                                  );
                              if (mounted) {
                                setState(() {
                                  if (selected?.startsWith('custom:') == true) {
                                    _customCategoryId = selected!.substring(7);
                                    _category = core.PreferenceCategory.OTHER;
                                  } else if (selected != null) {
                                    _customCategoryId = null;
                                    _category =
                                        core.enumByName(
                                          core.PreferenceCategory.values,
                                          selected,
                                        ) ??
                                        core.PreferenceCategory.OTHER;
                                  }
                                  if (widget.store.visibleCategories.every(
                                    (item) => item.id != _customCategoryId,
                                  )) {
                                    _customCategoryId = null;
                                  }
                                });
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _nativeFormField(
                      '星级',
                      Row(
                        key: const ValueKey('pref-stars'),
                        children: [
                          for (final value in core.StarLevel.values)
                            Expanded(
                              child: IconButton(
                                key: ValueKey('pref-star-${value.value}'),
                                tooltip: '${value.value} 星',
                                constraints: const BoxConstraints.tightFor(
                                  height: 40,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: () => setState(() => _stars = value),
                                icon: Icon(
                                  value.value <= _stars.value
                                      ? Icons.star
                                      : Icons.star_border,
                                  size: 19,
                                  color: value.value <= _stars.value
                                      ? LingTheme.of(context).palette.primary
                                      : LingTheme.of(context).palette.outline,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              _nativeFormField(
                '共同喜好标记',
                LingSelect<core.CommonPreferenceStatus>(
                  key: const ValueKey('pref-common'),
                  value: _common,
                  items: [
                    for (final value in core.CommonPreferenceStatus.values)
                      DropdownMenuItem(
                        value: value,
                        child: Text(_commonLabels[value]!),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _common = value ?? _common),
                ),
              ),
              _nativeFormField(
                '小本本',
                TextField(
                  key: const ValueKey('pref-note'),
                  controller: _note,
                  decoration: const InputDecoration(
                    hintText: '补充说明',
                    filled: true,
                  ),
                  maxLines: 2,
                  maxLength: 200,
                ),
              ),
              _nativeFormField(
                '图片',
                ItemImageField(
                  onChanged: (bytes) {
                    _pendingImage = bytes;
                    _clearImage = false;
                  },
                  onRemoved: () {
                    _pendingImage = null;
                    _clearImage = true;
                  },
                  preview: ItemImage(
                    client: widget.client,
                    entity: 'PREFERENCE_ITEM',
                    itemId: widget.item.id,
                    imageId: widget.item.imageId,
                    pending: widget.item.imagePending,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('name-save'),
            onPressed: _save,
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  Widget _design(BuildContext context) {
    final page = DesignPage('preference-editor');
    final missing = _name.text.trim().isEmpty;
    final body =
        '${designField(
          'pref-name',
          '名称',
          designTextField(page, 'pref-name', _name.text, (value) => setState(() => _name.text = value), placeholder: '例如：草莓蛋糕', invalid: missing && _missing),
          required: true,
          error: missing && _missing ? '请填写喜好名称' : null,
        )}'
        '${designField('pref-type', '类型', '<div id="pref-type" class="segd wide">${core.PreferenceType.values.map((type) => page.button(type == core.PreferenceType.LIKE ? '喜欢' : '不喜欢', () => setState(() => _type = type), css: '', selected: _type == type)).join()}</div>')}'
        '<div class="field2">${designField('pref-category', '分类', designSelect(page, 'pref-category', core.PreferenceCategory.values, _category, (category) => category.label, (category) => setState(() => _category = category)))}'
        '${designField('pref-stars', '星级', '<div id="pref-stars" class="starsin">${core.StarLevel.values.map((star) => '<button class="sr${star.value <= _stars.value ? ' on' : ''}" type="button" aria-label="${star.value} 星"'
            ' aria-pressed="${star == _stars}" ${page.action(() => setState(() => _stars = star))}>★</button>').join()}</div>')}</div>'
        '${designField('pref-common', '共同喜好标记', designSelect(page, 'pref-common', core.CommonPreferenceStatus.values, _common, (status) => _commonLabels[status]!, (status) => setState(() => _common = status)))}'
        '${designField(
          'pref-note',
          '小本本',
          designTextField(page, 'pref-note', _note.text, (value) => setState(() => _note.text = value), placeholder: '补充说明', area: true, invalid: _note.text.length > 200),
          counter: '${_note.text.length} / 200',
          error: _note.text.length > 200 ? '小本本不超过 200 字' : null,
        )}'
        '${designField('pref-image', '图片', designImagePicker(page, _pendingImage ?? (_clearImage ? null : _existingImage), _pickImage, onRemove: _pendingImage != null || (!_clearImage && widget.item.imageId != null) ? () => setState(() {
                _pendingImage = null;
                _clearImage = true;
              }) : null), error: _imageError)}';
    return _designEditor(
      context,
      page,
      widget.title,
      body,
      missing || _note.text.length > 200 ? null : _save,
      widget.formContext,
      widget.navigation,
    );
  }
}

/// 礼物编辑。分类、等级、场合、状态、优先级带默认值（需求 11.2）。
class _GiftEditor extends StatefulWidget {
  const _GiftEditor({
    required this.item,
    required this.title,
    required this.preferences,
    required this.formContext,
    required this.client,
    this.navigation,
  });

  final GiftItem item;
  final String title;
  final List<PreferenceItem> preferences;
  final String formContext;
  final LingClient client;
  final DesignNavigation? navigation;

  @override
  State<_GiftEditor> createState() => _GiftEditorState();
}

class _GiftEditorState extends State<_GiftEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.item.name,
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.item.note,
  );
  var _missing = false;
  Uint8List? _pendingImage;
  Uint8List? _existingImage;
  bool _clearImage = false;
  String? _imageError;
  late core.GiftCategory _category = widget.item.category;
  late core.GiftLevel _level = widget.item.level;
  late core.GiftOccasion _occasion = widget.item.occasion;
  late core.BudgetRange _budget = widget.item.budget;
  late core.GiftStatus _status = widget.item.status;
  late core.Priority _priority = widget.item.priority;
  late String? _linked = widget.item.preferenceId;
  late bool _sourceDeleted = widget.item.sourceDeleted;
  late String? _plan = widget.item.planDate;
  late String? _given = widget.item.givenDate;

  @override
  void initState() {
    super.initState();
    _loadExistingImage();
  }

  Future<void> _loadExistingImage() async {
    if (widget.item.imageId == null) return;
    try {
      final image = await widget.client.itemImageBytes(
        'GIFT_ITEM',
        widget.item.id,
        widget.item.imageId,
      );
      if (mounted) setState(() => _existingImage = image);
    } catch (_) {
      // Existing image failure must not block editing other fields.
    }
  }

  Future<void> _pickImage() async {
    final result = await _chooseDesignImage();
    if (!mounted) return;
    setState(() {
      _imageError = result.error;
      if (result.bytes != null) {
        _pendingImage = result.bytes;
        _clearImage = false;
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool given) async {
    final current = given ? _given : _plan;
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(current ?? '') ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted)
      setState(() {
        final value =
            '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        if (given)
          _given = value;
        else
          _plan = value;
      });
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      setState(() => _missing = true);
      return;
    }
    if (_note.text.length > 200) return;
    final item = widget.item;
    item.pendingImage = _pendingImage;
    item.clearImage = _clearImage;
    item.removedImageId = _clearImage ? item.imageId : null;
    if (_clearImage) {
      item.imageId = null;
    }

    item
      ..name = _name.text.trim()
      ..note = _note.text.trim()
      ..category = _category
      ..level = _level
      ..occasion = _occasion
      ..budget = _budget
      ..status = _status
      ..priority = _priority
      ..preferenceId = _linked
      ..sourceDeleted = _sourceDeleted
      ..planDate = _plan
      ..givenDate =
          _given ??
          ((_status == core.GiftStatus.GIVEN ||
                  _status == core.GiftStatus.RECEIVED)
              ? DateTime.now().toIso8601String().substring(0, 10)
              : null)
      ..updatedAt = DateTime.now().millisecondsSinceEpoch;
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    if (useDesignSurface) return _design(context);
    return KeyedSubtree(
      key: const ValueKey('gift-editor-page'),
      child: _nativeEditorPage(
        key: const ValueKey('gift-editor'),
        title: widget.title,
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _nativeFormField(
                '礼物名称 *',
                TextField(
                  key: const ValueKey('name-field'),
                  controller: _name,
                  autofocus: false,
                  decoration: InputDecoration(
                    hintText: '例如：蓝牙耳机',
                    filled: true,
                    errorText: _missing ? '请填写礼物名称' : null,
                  ),
                  onChanged: (_) {
                    if (_missing && _name.text.trim().isNotEmpty)
                      setState(() => _missing = false);
                  },
                ),
              ),
              _nativeFormField(
                '关联喜好',
                Row(
                  children: [
                    Expanded(
                      child: KeyedSubtree(
                        key: ValueKey(_linked),
                        child: LingSelect<String>(
                          key: const ValueKey('gift-source'),
                          value: _linked,
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('无来源'),
                            ),
                            for (final item in widget.preferences)
                              DropdownMenuItem(
                                value: item.id,
                                child: Text(
                                  item.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            if (_linked != null &&
                                widget.preferences.every(
                                  (item) => item.id != _linked,
                                ))
                              DropdownMenuItem(
                                value: _linked,
                                child: const Text('来源已删除'),
                              ),
                          ],
                          onChanged: (value) => setState(() {
                            _linked = value;
                            _sourceDeleted = false;
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: const ValueKey('gift-unlink'),
                      onPressed: _linked != null || _sourceDeleted
                          ? () => setState(() {
                              _linked = null;
                              _sourceDeleted = false;
                            })
                          : null,
                      child: const Text('解除关联'),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _menu(
                      '分类',
                      _category.label,
                      core.GiftCategory.values,
                      (value) => value.label,
                      (value) => setState(() => _category = value),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _menu(
                      '等级',
                      _levelLabels[_level]!,
                      core.GiftLevel.values,
                      (value) => _levelLabels[value]!,
                      (value) => setState(() => _level = value),
                    ),
                  ),
                ],
              ),
              _menu(
                '场合',
                _occasion.label,
                core.GiftOccasion.values,
                (value) => value.label,
                (value) => setState(() => _occasion = value),
              ),
              Row(
                children: [
                  Expanded(
                    child: _menu(
                      '状态',
                      _giftStatusLabel(_status),
                      core.GiftStatus.values,
                      _giftStatusLabel,
                      (value) => setState(() => _status = value),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _menu(
                      '优先级',
                      _priorityLabels[_priority]!,
                      core.Priority.values,
                      (value) => _priorityLabels[value]!,
                      (value) => setState(() => _priority = value),
                    ),
                  ),
                ],
              ),
              _menu(
                '预算档',
                _budget.label,
                core.BudgetRange.values,
                (value) => value.label,
                (value) => setState(() => _budget = value),
              ),
              Row(
                children: [
                  Expanded(
                    child: _nativeFormField(
                      '计划日期',
                      OutlinedButton.icon(
                        key: const ValueKey('gift-plan-date'),
                        onPressed: () => _pickDate(false),
                        icon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 15,
                        ),
                        label: Text(
                          _plan ?? '年 / 月 / 日',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _nativeFormField(
                      '送出日期',
                      OutlinedButton.icon(
                        key: const ValueKey('gift-given-date'),
                        onPressed: () => _pickDate(true),
                        icon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 15,
                        ),
                        label: Text(
                          _given ?? '年 / 月 / 日',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              _nativeFormField(
                '小本本',
                TextField(
                  controller: _note,
                  decoration: const InputDecoration(
                    hintText: '补充说明',
                    filled: true,
                  ),
                  maxLines: 2,
                  maxLength: 200,
                ),
              ),
              _nativeFormField(
                '图片',
                ItemImageField(
                  onChanged: (bytes) {
                    _pendingImage = bytes;
                    _clearImage = false;
                  },
                  onRemoved: () {
                    _pendingImage = null;
                    _clearImage = true;
                  },
                  preview: ItemImage(
                    client: widget.client,
                    entity: 'GIFT_ITEM',
                    itemId: widget.item.id,
                    imageId: widget.item.imageId,
                    pending: widget.item.imagePending,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('name-save'),
            onPressed: _save,
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  Widget _design(BuildContext context) {
    final page = DesignPage('gift-editor');
    final missing = _name.text.trim().isEmpty;
    final names = {for (final item in widget.preferences) item.id: item.name};
    final sources = <String?>[
      null,
      ...names.keys,
      if (_linked != null && !names.containsKey(_linked)) _linked,
    ];
    void changeSource(String? source) => setState(() {
      _linked = source;
      _sourceDeleted = false;
    });
    String select<T>(
      String id,
      String label,
      List<T> values,
      T value,
      String Function(T) text,
      ValueChanged<T> change,
    ) => designField(
      id,
      label,
      designSelect(
        page,
        id,
        values,
        value,
        text,
        (value) => setState(() => change(value)),
      ),
    );
    final body =
        '${designField(
          'gift-name',
          '礼物名称',
          designTextField(page, 'gift-name', _name.text, (value) => setState(() => _name.text = value), placeholder: '例如：蓝牙耳机', invalid: missing && _missing),
          required: true,
          error: missing && _missing ? '请填写礼物名称' : null,
        )}'
        '${designField('gift-source', '关联喜好', '<div class="linkrow">${designSelect(page, 'gift-source', sources, _linked, (id) => id == null ? (_sourceDeleted ? '来源喜好已删除' : '无关联喜好') : names[id] ?? '来源喜好已删除', changeSource)}'
            '${page.button('解除关联', _linked != null || _sourceDeleted ? () => changeSource(null) : null, css: 'btn sm')}</div>')}'
        '<div class="field3">'
        '${select('gift-category', '分类', core.GiftCategory.values, _category, (item) => item.label, (value) => _category = value)}'
        '${select('gift-level', '等级', core.GiftLevel.values, _level, (item) => _levelLabels[item]!, (value) => _level = value)}'
        '${select('gift-occasion', '场合', core.GiftOccasion.values, _occasion, (item) => item.label, (value) => _occasion = value)}</div>'
        '<div class="field3">'
        '${select('gift-state', '状态', core.GiftStatus.values, _status, _giftStatusLabel, (value) {
          _status = value;
          if (_given == null && (value == core.GiftStatus.GIVEN || value == core.GiftStatus.RECEIVED)) {
            _given = DateTime.now().toIso8601String().substring(0, 10);
          }
        })}'
        '${select('gift-priority', '优先级', core.Priority.values, _priority, (item) => _priorityLabels[item]!, (value) => _priority = value)}'
        '${select('gift-budget', '预算档', core.BudgetRange.values, _budget, (item) => item.label, (value) => _budget = value)}</div>'
        '<div class="field2">${designField('gift-plan', '计划日期', designTextField(page, 'gift-plan', _plan ?? '', (value) => setState(() => _plan = value.isEmpty ? null : value), type: 'date'))}'
        '${designField('gift-given', '送出日期', designTextField(page, 'gift-given', _given ?? '', (value) => setState(() => _given = value.isEmpty ? null : value), type: 'date'))}</div>'
        '${designField(
          'gift-note',
          '小本本',
          designTextField(page, 'gift-note', _note.text, (value) => setState(() => _note.text = value), placeholder: '补充说明', area: true, invalid: _note.text.length > 200),
          counter: '${_note.text.length} / 200',
          error: _note.text.length > 200 ? '小本本不超过 200 字' : null,
        )}'
        '${designField('gift-image', '图片', designImagePicker(page, _pendingImage ?? (_clearImage ? null : _existingImage), _pickImage, onRemove: _pendingImage != null || (!_clearImage && widget.item.imageId != null) ? () => setState(() {
                _pendingImage = null;
                _clearImage = true;
              }) : null), error: _imageError)}';
    return _designEditor(
      context,
      page,
      widget.title,
      body,
      missing || _note.text.length > 200 ? null : _save,
      widget.formContext,
      widget.navigation,
    );
  }

  Widget _menu<T>(
    String label,
    String current,
    List<T> values,
    String Function(T) text,
    ValueChanged<T> onChanged,
  ) {
    return _nativeFormField(
      label,
      LingSelect<T>(
        key: ValueKey('gift-$label'),
        value: values.firstWhere(
          (value) => text(value) == current,
          orElse: () => values.first,
        ),
        items: [
          for (final value in values)
            DropdownMenuItem(
              value: value,
              child: Text(text(value), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    );
  }
}
