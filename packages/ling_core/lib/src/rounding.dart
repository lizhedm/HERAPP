/// 规则版本号。任何确定性映射的口径变更都递增本值，客户端据此清空派生缓存重算（技术方案 1.4）。
/// 与 tests/lib/rules.py 的 RULE_VERSION 保持一致，test/rule_version_test.dart 对照 oracle 固定数据。
const int kRuleVersion = 2;

/// 需求口径的四舍五入：0.5 向上进位。
///
/// Dart 的 `round()` 对正数同样是 0.5 进位，但对负数是远离零，参考实现为
/// `floor(x + 0.5)` / `ceil(x - 0.5)`。这里逐字复刻参考实现，保证跨语言对同一浮点输入得出同一整数。
int roundHalfUp(num value) =>
    value >= 0 ? (value + 0.5).floor() : (value - 0.5).ceil();
