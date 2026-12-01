import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/settings/connection_settings.dart';
import 'package:material_ui/material_ui.dart';

import 'offline_client_test.dart' show MemoryStorage;

void main() {
  testWidgets('后端配置校验地址并保存，令牌输入保持遮蔽', (tester) async {
    final storage = MemoryStorage();
    ConnectionSettings? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConnectionEditor(
            storage: storage,
            onSaved: (value) => saved = value,
          ),
        ),
      ),
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('connection-token')))
          .obscureText,
      isTrue,
    );
    await tester.enterText(
      find.byKey(const ValueKey('connection-url')),
      '/invalid',
    );
    await tester.enterText(
      find.byKey(const ValueKey('connection-token')),
      'fixture',
    );
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('connection-url')),
      'https://example.test/',
    );
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(saved?.baseUrl, 'https://example.test');
    expect((await ConnectionSettings.load(storage))?.token, 'fixture');
  });
}
