import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/design/design_page.dart';

void main() {
  test('确认弹窗安全显示条目名，取消与确认分开回调', () {
    final page = DesignPage('dialog');
    bool? result;
    final overlay = designConfirmation(
      page,
      title: '删除 <草莓>',
      message: '删除后不可恢复。',
      notes: ['关联礼物保留'],
      onCancel: () => result = false,
      onConfirm: () => result = true,
    );
    expect(overlay, contains('role="alertdialog"'));
    expect(overlay, contains('删除 &lt;草莓&gt;'));
    expect(overlay, contains('关联礼物保留'));
    page.dispatch('0');
    expect(result, isFalse);
    page.dispatch('2');
    expect(result, isTrue);
  });

  test('输入事件与按钮事件分开分发', () {
    final page = DesignPage('form');
    String? text;
    final attribute = page.input((value) => text = value);
    expect(attribute, 'data-input="0"');
    page.dispatch('0');
    expect(text, isNull);
    page.dispatchInput('0', '真实输入');
    expect(text, '真实输入');
  });
  test('用户内容作为文本，点击和长按走独立回调', () {
    final page = DesignPage('test');
    final actions = <String>[];
    final click = page.action(() => actions.add('click'));
    final hold = page.action(() => actions.add('hold'), event: 'hold');
    page.html =
        '<article $click $hold>${designText('<img src=x onerror="bad()">')}</article>';
    expect(page.html, contains('&lt;img'));
    expect(page.html, isNot(contains('<img')));
    expect(page.html, contains('data-action="0"'));
    expect(page.html, contains('data-hold="1"'));
    page.dispatch('1');
    page.dispatch('0');
    expect(actions, ['hold', 'click']);
  });
}
