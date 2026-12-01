import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../design/design_page.dart';
import 'preference_filter.dart';

String designPreferenceFilters(
  DesignPage page,
  PreferenceFilter preference,
  GiftFilter gift, {
  required bool forGifts,
  required bool wide,
  required bool expanded,
  required bool categoriesExpanded,
  required int matches,
  required void Function(VoidCallback) update,
  required VoidCallback toggleMore,
  required VoidCallback toggleCategories,
  required VoidCallback close,
  required VoidCallback reset,
}) {
  String group<T>(
    String label,
    Iterable<T> values,
    bool Function(T) active,
    String Function(T) text,
    ValueChanged<T> toggle, {
    String footer = '',
  }) =>
      '<div class="fgroup"><h4>${designText(label)}<em>多选</em></h4><div class="chips">${values.map((value) => page.button(text(value), () => update(() => toggle(value)), css: 'chip', selected: active(value))).join()}</div>$footer</div>';

  String multiple<T>(
    String label,
    List<T> values,
    Set<T> selected,
    String Function(T) text,
  ) => group(label, values, selected.contains, text, (value) {
    if (!selected.remove(value)) selected.add(value);
  });

  String binary(
    String label,
    bool? selected,
    ValueChanged<bool?> change, {
    String yes = '是',
    String no = '否',
  }) => group(
    label,
    const [true, false],
    (value) => selected == value,
    (value) => value ? yes : no,
    (value) => change(selected == value ? null : value),
  );

  final common = forGifts
      ? [
          multiple(
            '状态',
            core.GiftStatus.values,
            gift.statuses,
            designGiftStatusText,
          ),
          multiple(
            '分类',
            core.GiftCategory.values,
            gift.categories,
            (item) => item.label,
          ),
          multiple(
            '优先级',
            core.Priority.values,
            gift.priorities,
            (item) => const ['低', '中', '高'][item.index],
          ),
        ]
      : [
          multiple(
            '类型',
            core.PreferenceType.values,
            preference.types,
            (item) => item == core.PreferenceType.LIKE ? '喜欢' : '不喜欢',
          ),
          group(
            '分类',
            categoriesExpanded
                ? core.PreferenceCategory.values
                : core.PreferenceCategory.values.take(6),
            preference.categories.contains,
            (item) => item.label,
            (item) {
              if (!preference.categories.remove(item)) {
                preference.categories.add(item);
              }
            },
            footer: page.button(
              categoriesExpanded
                  ? '收起分类'
                  : '展开全部（${core.PreferenceCategory.values.length}）',
              toggleCategories,
              css: 'btn text sm',
            ),
          ),
          multiple(
            '星级',
            core.StarLevel.values,
            preference.stars,
            (item) => '${item.value} 星',
          ),
        ];
  final more = forGifts
      ? [
          multiple(
            '等级',
            core.GiftLevel.values,
            gift.levels,
            (item) => const ['小', '中', '大', '重大'][item.index],
          ),
          multiple(
            '场合',
            core.GiftOccasion.values,
            gift.occasions,
            (item) => item.label,
          ),
          multiple(
            '预算档',
            core.BudgetRange.values,
            gift.budgets,
            (item) => item.label,
          ),
          binary(
            '关联喜好',
            gift.linked,
            (value) => gift.linked = value,
            yes: '有关联',
            no: '无关联',
          ),
        ]
      : [
          multiple(
            '共同喜好',
            core.CommonPreferenceStatus.values,
            preference.commons,
            (item) =>
                const ['共同喜欢', '共同不喜欢', '意见不同', '待确认', '独立喜好'][item.index],
          ),
          binary(
            '已加入礼物',
            preference.giftAdded,
            (value) => preference.giftAdded = value,
          ),
          binary(
            '有图片',
            preference.hasImage,
            (value) => preference.hasImage = value,
          ),
        ];
  final contents =
      '${common.join()}<button type="button" class="foldbtn" ${page.action(toggleMore)} aria-expanded="$expanded">'
      '${designIcon('chevR', size: 15)}更多筛选（${more.length} 项）</button>'
      '${expanded ? '<div class="foldbody">${more.join()}</div>' : ''}';
  final resetButton = page.button(
    wide ? '重置' : '重置筛选',
    reset,
    css: 'btn text sm',
  );
  if (wide) {
    return '<aside class="sidepanel" aria-label="筛选"><div class="sp-head">'
        '<div class="sp-ttl"><b>筛选</b><em>共 $matches 条匹配</em></div><div class="sp-acts">'
        '$resetButton${page.iconButton('×', '收起筛选', close)}</div></div><div class="sp-body">$contents</div></aside>';
  }
  return '<div class="scrim" ${page.action(close)}></div><section class="sheet tall" role="dialog" aria-modal="true" aria-labelledby="filter-title" tabindex="-1">'
      '<span class="sheet-grip"></span><div class="sheet-head"><b id="filter-title">筛选</b>$resetButton</div>'
      '<div class="sheet-body">$contents</div><div class="sheet-foot">'
      '${page.button('查看 $matches 条结果', close, css: 'btn wide fill')}</div></section>';
}

String designGiftStatusText(core.GiftStatus value) =>
    const ['想法', '待购买', '已购买', '已送出', '已收到', '已取消', '已归档'][value.index];

String designGiftStatusClass(core.GiftStatus status) => switch (status) {
  core.GiftStatus.TO_BUY => 'tobuy',
  core.GiftStatus.CANCELLED => 'cancel',
  _ => status.name.toLowerCase(),
};

String designGiftStatusPanel(
  DesignPage page,
  String name,
  core.GiftStatus current,
  String anchor,
  bool wide,
  ValueChanged<core.GiftStatus?> close,
) {
  final cls = wide ? 'menu wide' : 'sheet tall';
  final rows =
      '<div class="statelist">${core.GiftStatus.values.map((value) {
        final detail = switch (value) {
          core.GiftStatus.GIVEN || core.GiftStatus.RECEIVED => '自动写入送出日期',
          core.GiftStatus.CANCELLED || core.GiftStatus.ARCHIVED => '从主列表移除',
          _ => null,
        };
        return '<button type="button" class="sl-row${value == current ? ' on' : ''}" ${page.action(() => close(value))}>'
            '<span class="st ${designGiftStatusClass(value)}">${designGiftStatusText(value)}</span>'
            '${value == current ? '<span class="sl-cur">当前</span>' : ''}${detail == null ? '' : '<em>$detail</em>'}</button>';
      }).join()}</div>';
  return '<div class="${wide ? 'ovl-catch' : 'scrim'}" ${page.action(() => close(null))}></div>'
      '<section class="$cls" role="dialog" tabindex="-1" data-anchor-id="${designText(anchor)}" data-placement="below" aria-label="礼物状态">'
      '${wide ? '' : '<span class="sheet-grip"></span>'}<div class="${wide ? 'menu-head' : 'sheet-head'}">'
      '<b>${designText(name)} · 状态</b><em>当前 ${designGiftStatusText(current)}</em></div>'
      '<div class="${wide ? 'menu-body' : 'sheet-body'}">$rows'
      '<div class="card flat"><h3 class="sec-ttl">已送出与已收到</h3>'
      '<dl class="cmp"><div><dt>已送出</dt><dd>已寄出或交付，尚未确认收到</dd></div>'
      '<div><dt>已收到</dt><dd>TA已确认收到</dd></div></dl></div></div></section>';
}
