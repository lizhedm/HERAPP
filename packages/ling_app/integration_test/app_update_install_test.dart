// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:integration_test/integration_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // SYS-H-018 [P0] 安装前校验包名与签名并交由系统确认覆盖安装
  // 需求 REQ-16-74 / 章节 12.8
  // 屏幕 H12, H6
  // given: 新版本安装包已下载到本地缓存
  // when: 点击安装，分别使用有效安装包、包名或签名不一致的安装包
  // then: 包名或签名不一致时拒绝安装并提示安装包校验失败
  // then: 有效安装包交由系统安装器发起覆盖安装，授权与确认均由系统弹窗处理
  // then: 用户取消系统弹窗后保留当前版本及再次安装入口
  testWidgets('安装包校验与系统安装', (tester) async {
    // 实现 SYS-H-018 的断言
  }, skip: true);

}
