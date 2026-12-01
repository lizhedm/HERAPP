import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/design/design_document.dart';
import 'package:ling_app/design/design_page.dart';
import 'package:ling_app/prefs/preference_design.dart';
import 'package:ling_app/prefs/preference_filter.dart';
import 'package:ling_app/trend/trend_design.dart';
import 'package:ling_app/trend/trend_data.dart';
import 'package:ling_app/timewall/month_view.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/timewall/time_wall_design.dart';
import 'package:ling_core/ling_core.dart' as core;

void main() {
  test('设计版总结卡只显示内容，不展示 AI 或手动来源标签', () {
    final page = designMonth(
      year: 2026,
      month: 11,
      days: const [
        DayRecord(
          date: '2026-11-01',
          synced: true,
          messageCount: 1,
          aiSummary: '自动总结',
        ),
        DayRecord(
          date: '2026-11-02',
          synced: true,
          messageCount: 1,
          aiSummary: '旧总结',
          userSummary: '我的总结',
        ),
      ],
      summary: PeriodSummary.empty,
      states: MonthCardStates(core.CardState.SUMMARY),
      hidden: false,
      previous: () {},
      next: () {},
      selectMonth: () {},
      toggle: (_) {},
      open: (_) {},
      actions: (_) {},
    );
    expect(page.html, contains('自动总结'));
    expect(page.html, contains('我的总结'));
    expect(page.html, isNot(contains('dc-src')));
    expect(page.html, isNot(contains('手动编辑')));
    expect(page.html, isNot(contains('AI 生成')));
  });

  test('设计页面包含共享样式、导航、弹层和输入事件桥接', () {
    final html = buildDesignDocument(
      styles: const ['body{color:red}'],
      fonts: const ['@font-face{font-family:Archivo}'],
    );

    expect(html, contains('body{color:red}'));
    expect(html, contains('font-family:Archivo'));
    expect(html, contains('id="page-pane"'));
    expect(html, contains('id="page-overlays"'));
    expect(html, contains('id="page-nav"'));
    expect(html, contains('id="page-sidebar"'));
    expect(html, contains('data-action'));
    expect(html, contains('data-hold'));
    expect(html, contains('data-input'));
    expect(html, contains('data-destination'));
    expect(html, contains('selectionStart'));
    expect(html, contains('scrollTop'));
  });

  test('页面更新时保留正在输入的值和光标', () {
    final html = buildDesignDocument(styles: const [], fonts: const []);
    expect(html, contains('liveValue'));
    expect(html, contains('next.value=liveValue'));
    expect(html, contains('next.setSelectionRange(start,end)'));
  });

  test('文本输入合并更新并在提交前刷新状态', () {
    final html = buildDesignDocument(styles: const [], fonts: const []);
    expect(html, contains('inputTimer=setTimeout'));
    expect(html, contains('flushInput();const nav='));
  });

  test('长按弹层标出关联的日卡片', () {
    final html = buildDesignDocument(styles: const [], fonts: const []);
    expect(html, contains("document.querySelectorAll('.daycard.sel')"));
    expect(
      html,
      contains("document.querySelector('#page-overlays [data-anchor-id]')"),
    );
    expect(html, contains("classList.add('sel')"));
  });

  test('设计文档资源只加载和编码一次', () async {
    var styleReads = 0;
    var fontReads = 0;
    final cache = DesignDocumentCache(
      loadStyle: (_) async {
        styleReads++;
        return 'body{color:red}';
      },
      loadFont: (_) async {
        fontReads++;
        return ByteData.view(Uint8List.fromList([1, 2, 3]).buffer);
      },
    );

    final documents = await Future.wait([cache.load(), cache.load()]);
    expect(identical(documents.first, documents.last), isTrue);
    expect(await cache.load(), documents.first);
    expect(styleReads, 5);
    expect(fontReads, 6);
    expect(documents.first, contains('data:font/ttf;base64,AQID'));
  });

  test('表单使用紧凑页眉和可操作的图片选择位', () {
    final header = designHeader('添加喜好', large: false);
    final page = DesignPage('fixture');
    final empty = designImagePicker(page, null, () {});
    final selected = designImagePicker(
      page,
      Uint8List.fromList([1, 2, 3]),
      () {},
      onRemove: () {},
    );

    expect(header, contains('class="appbar"'));
    expect(header, isNot(contains('class="appbar large"')));
    expect(empty, contains('class="ip-add"'));
    expect(empty, contains('data-action="0"'));
    expect(selected, contains('data:image/jpeg;base64,AQID'));
    expect(selected, contains('移除图片'));
  });

  test('喜好筛选默认只展示六个分类，展开后显示全部', () {
    String render(bool categoriesExpanded) => designPreferenceFilters(
      DesignPage('filter'),
      PreferenceFilter(),
      GiftFilter(),
      forGifts: false,
      wide: false,
      expanded: false,
      categoriesExpanded: categoriesExpanded,
      matches: 0,
      update: (change) => change(),
      toggleMore: () {},
      toggleCategories: () {},
      close: () {},
      reset: () {},
    );

    final hidden = core.PreferenceCategory.values[6].label;
    expect(render(false), contains('展开全部'));
    expect(render(false), isNot(contains('>$hidden</button>')));
    expect(render(true), contains('>$hidden</button>'));
  });

  test('有数据的趋势页从 Tab 开始，不插入大标题', () {
    expect(
      designTrendFrame('<nav class="tabs"></nav>', '<div class="pnav"></div>'),
      '<nav class="tabs"></nav><div class="pnav"></div>',
    );
    expect(
      designTrendFrame('<nav></nav>', '<div></div>', empty: true),
      contains('appbar large'),
    );
  });

  test('趋势面积层在缺评估日期断开', () {
    final chart = designTrendChart(
      DesignPage('trend'),
      const [
        TrendPoint(label: '1', value: 70, anchor: '2026-03-01'),
        TrendPoint(label: '2', value: 72, anchor: '2026-03-02'),
        TrendPoint(label: '3', value: null, anchor: '2026-03-03'),
        TrendPoint(label: '4', value: 76, anchor: '2026-03-04'),
        TrendPoint(label: '5', value: 78, anchor: '2026-03-05'),
      ],
      const [
        [70, 72, null, 76, 78],
      ],
      const ['总分'],
      (_) {},
    );
    expect(RegExp('class="cl-area"').allMatches(chart), hasLength(2));
  });
}
