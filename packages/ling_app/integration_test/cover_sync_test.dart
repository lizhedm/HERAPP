// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:integration_test/integration_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // SYS-COVER-004 [P0] 同步预取封面图，按内容哈希缓存且不参与条目图片淘汰
  // 需求 REQ-16-33, REQ-16-60 / 章节 5.2, 3.12
  // 屏幕 A1, C1
  // given: 测试后端为 30 个有消息的日期分配同一张封面图
  // when: 执行一次同步，随后替换后端原图再同步一次
  // then: 首次同步只下载一张封面图，30 个日期共用同一份本地文件
  // then: 原图替换后第二次同步下载新图，删除不再被引用的旧图
  // then: 条目图片缓存超过 200 MB 触发淘汰时封面图不被删除
  // then: 封面图下载失败不写入 SyncState.failedDates，同步结果状态不变
  // then: 清除缓存后封面图被清空，随即单独请求封面分配并重新下载，不等待下一次同步
  testWidgets('封面预取与哈希缓存', (tester) async {
    // 实现 SYS-COVER-004 的断言
  }, skip: true);

}
