// 读取 tests/oracle_fixtures.json，让 Dart 规则实现与 Python 参考实现对同一批输入输出断言。

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// 一条 oracle 输入输出对。
class OracleCase {
  OracleCase(Map<String, dynamic> raw)
      : args = (raw['args'] as List?) ?? const [],
        kwargs = (raw['kwargs'] as Map?)?.cast<String, dynamic>() ?? const {},
        expect = raw['expect'];

  final List<dynamic> args;
  final Map<String, dynamic> kwargs;
  final dynamic expect;

  @override
  String toString() => jsonEncode({'args': args, 'kwargs': kwargs});
}

Map<String, dynamic>? _fixtures;

Map<String, dynamic> _load() {
  if (_fixtures != null) return _fixtures!;
  // dart test 以包根目录为工作目录。
  final file = File('../../tests/oracle_fixtures.json');
  _fixtures = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  return _fixtures!;
}

/// fixtures 声明的规则版本，与 ling_core 的 kRuleVersion 对照。
int fixtureRuleVersion() => _load()['ruleVersion'] as int;

/// 取用例 [id] 的全部输入输出对。fixtures 缺少该用例时测试失败。
List<OracleCase> oracleCases(String id) {
  final oracles = _load()['oracles'] as Map<String, dynamic>;
  final entry = oracles[id] as Map<String, dynamic>?;
  if (entry == null) fail('oracle_fixtures.json 缺少 $id');
  final cases = (entry['cases'] as List).cast<Map<String, dynamic>>();
  if (cases.isEmpty) fail('$id 没有输入输出对');
  return [for (final c in cases) OracleCase(c)];
}

/// 对 [id] 的每一对输入执行 [actual] 并与期望值比较。
void checkOracle(String id, dynamic Function(OracleCase c) actual) {
  for (final c in oracleCases(id)) {
    expect(actual(c), equals(c.expect), reason: '$id 输入 $c');
  }
}

/// JSON 数字转 int。fixtures 中的分数都是整数。
int? asInt(dynamic v) => v == null ? null : (v as num).toInt();

List<num> asNums(dynamic v) => (v as List).cast<num>();

List<int> asInts(dynamic v) => [for (final x in v as List) (x as num).toInt()];
