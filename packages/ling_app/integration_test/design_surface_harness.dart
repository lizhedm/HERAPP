import 'package:ling_app/shell/app_shell.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/prefs/preference_page.dart';
import 'package:ling_app/prefs/preference_store.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

class _FixtureClient extends LingClient {
  _FixtureClient() : super(baseUrl: 'https://fixture.test', token: 'fixture');

  @override
  Future<DayFileDto> dayFile(String date) async => DayFileDto(
    messages: [
      for (var index = 0; index < 24; index++)
        DayMessageDto(
          id: 'fixture-$index',
          senderId: index.isEven ? 'me' : 'ta',
          timestamp: DateTime.parse('${date}T09:00:00')
              .add(Duration(minutes: index * 8))
              .toIso8601String(),
          type: 'TEXT',
          content: index.isEven ? '今天想和你分享一件开心的小事。' : '好呀，慢慢说，我在听。',
        ),
    ],
  );
}

void main() {
  final today = DateTime.now();
  final days = [
    for (var index = 0; index < 21; index++)
      DayRecord(
        date: DateTime(
          today.year,
          today.month,
          index + 1,
        ).toIso8601String().substring(0, 10),
        synced: true,
        messageCount: index % 7 == 0 ? 0 : 32 + index,
        status: index % 7 == 0 ? null : core.EvaluationStatus.SUCCESS,
        overallScore: index % 7 == 0 ? null : 65 + index,
        intimacyScore: index % 7 == 0 ? null : 60 + index,
        emotionScore: index % 7 == 0 ? null : 67 + index,
        emotionType: index % 2 == 0
            ? core.EmotionType.HAPPY
            : core.EmotionType.CALM,
        aiSummary: '今天一起分享了生活中的小事。',
      ),
  ];
  const theme = core.Theme.PAPER_CALENDAR;
  final client = _FixtureClient();
  final store = PreferenceStore(client)
    ..preferences.add(
      PreferenceItem(
        id: 'fixture',
        name: '向日葵',
        category: core.PreferenceCategory.OTHER,
        stars: core.StarLevel.S4,
        updatedAt: 1,
      ),
    )
    ..markLoaded();
  runApp(
    MaterialApp(
      theme: lingThemeData(theme),
      home: AppShell(
        days: days,
        theme: theme,
        client: client,
        preference: PreferencePage(store: store),
      ),
    ),
  );
}
