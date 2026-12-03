// 需求 14 章的 32 个枚举，tests/check_enums.py 双向对照成员。
//
// 需求中成员为中文的枚举以 ASCII 标识符表达，中文原文放在 label 字段，
// 成员顺序与需求一致，逐名对照由 test/enum_labels_test.dart 读取 tests/enum_snapshot.json 完成。
// label 字符串内不使用逗号、分号与花括号，check_enums.py 按这三个符号切分成员区。

/// 从 label 反查成员。未命中返回 null，调用方按数据异常处理。
T? _byLabel<T extends Enum>(
    List<T> values, String Function(T) labelOf, String label) {
  for (final v in values) {
    if (labelOf(v) == label) return v;
  }
  return null;
}

/// 按成员名反查。后端与日文件以成员名传输 ASCII 枚举。
T? enumByName<T extends Enum>(List<T> values, String? name) {
  if (name == null) return null;
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

// 14.1
enum CardState { COVER, SUMMARY }

// 14.2
enum PreferenceType { LIKE, DISLIKE }

// 14.3
enum PreferenceCategory {
  FOOD('饮食'),
  DRINK('饮品'),
  DESSERT('甜点'),
  MUSIC('音乐'),
  FILM_TV('影视'),
  ANIME('动漫'),
  GAME('游戏'),
  BOOK('书籍'),
  SPORT('运动'),
  TRAVEL('旅行'),
  PLACE('地点'),
  BRAND('品牌'),
  GIFT('礼物'),
  FLOWER('花卉'),
  COLOR('颜色'),
  ANIMAL('动物'),
  SCENT('气味'),
  HABIT('习惯'),
  TOPIC('话题'),
  ANNIVERSARY('纪念日'),
  OUTFIT('穿搭'),
  BEAUTY('美妆'),
  DIGITAL('数码'),
  HOME('家居'),
  COLLECTION('收藏'),
  OTHER('其他');

  const PreferenceCategory(this.label);
  final String label;
  static PreferenceCategory? fromLabel(String label) =>
      _byLabel(values, (v) => v.label, label);
}

// 14.4
enum CommonPreferenceStatus {
  COMMON_LIKE,
  COMMON_DISLIKE,
  CONFLICT,
  PENDING,
  INDEPENDENT
}

// 14.5
enum StarLevel {
  S1(1),
  S2(2),
  S3(3),
  S4(4),
  S5(5);

  const StarLevel(this.value);
  final int value;
  String get label => '$value';
}

// 14.6
enum GiftCategory {
  DAILY('日常小礼物'),
  BIRTHDAY('生日礼物'),
  ANNIVERSARY('纪念日大礼物'),
  FESTIVAL('节日礼物'),
  SURPRISE('惊喜礼物'),
  THANKS('感谢礼物'),
  APOLOGY('道歉礼物'),
  TRAVEL_SOUVENIR('旅行纪念'),
  CUSTOM('定制礼物'),
  EXPERIENCE('体验礼物'),
  PRACTICAL('实用礼物'),
  DIY('DIY 礼物'),
  COLLECTIBLE('收藏品'),
  MAJOR_GIFT('大额礼物'),
  OTHER('其他');

  const GiftCategory(this.label);
  final String label;
  static GiftCategory? fromLabel(String label) =>
      _byLabel(values, (v) => v.label, label);
}

// 14.7
enum GiftLevel { SMALL, MEDIUM, LARGE, MAJOR }

// 14.8
enum GiftOccasion {
  DAILY('日常'),
  BIRTHDAY('生日'),
  DATING_ANNIVERSARY('恋爱纪念日'),
  WEDDING_ANNIVERSARY('结婚纪念日'),
  VALENTINE('情人节'),
  QIXI('七夕'),
  CHRISTMAS('圣诞'),
  NEW_YEAR('新年'),
  SPRING_FESTIVAL('春节'),
  GRADUATION('毕业'),
  TRAVEL('旅行'),
  APOLOGY('道歉'),
  THANKS('感谢'),
  VISIT('探望'),
  SURPRISE('惊喜'),
  OTHER('其他');

  const GiftOccasion(this.label);
  final String label;
  static GiftOccasion? fromLabel(String label) =>
      _byLabel(values, (v) => v.label, label);
}

// 14.9
enum GiftStatus { IDEA, TO_BUY, BOUGHT, GIVEN, RECEIVED, CANCELLED, ARCHIVED }

// 14.10
enum Priority { LOW, MEDIUM, HIGH }

// 14.11
enum BudgetRange {
  R0_100('0-100'),
  R100_500('100-500'),
  R500_1000('500-1000'),
  R1000_5000('1000-5000'),
  R5000_PLUS('5000+'),
  PENDING('PENDING');

  const BudgetRange(this.label);
  final String label;
}

// 14.12
enum EmotionType {
  HAPPY('开心'),
  CALM('平静'),
  EXCITED('兴奋'),
  AFFECTIONATE('亲昵'),
  TOUCHED('感动'),
  DOTING('宠溺'),
  EXPECTANT('期待'),
  HEALED('治愈'),
  PLAYFUL('调皮'),
  PROUD('骄傲'),
  GRATEFUL('感激'),
  RELIEVED('释然'),
  NOSTALGIC('怀念'),
  BORED('无聊'),
  TIRED('疲惫'),
  DOWN('低落'),
  SAD('难过'),
  ANXIOUS('焦虑'),
  ANGRY('生气'),
  IRRITABLE('烦躁'),
  DISAPPOINTED('失望'),
  WRONGED('委屈'),
  AWKWARD('尴尬'),
  SURPRISED('惊讶'),
  HELPLESS('无奈'),
  JEALOUS('吃醋'),
  GUILTY('愧疚'),
  CONFLICTED('纠结'),
  INDIFFERENT('冷淡'),
  NEUTRAL('中性');

  const EmotionType(this.label);
  final String label;

  /// AI 评估结果以中文情绪名传输。枚举外的取值返回 null，视为数据异常（需求 9.4）。
  static EmotionType? fromLabel(String? label) =>
      label == null ? null : _byLabel(values, (v) => v.label, label);
}

// 14.13
enum EmotionColorFamily {
  WARM_YELLOW,
  PINK,
  LIGHT_GREEN,
  LIGHT_BLUE,
  ORANGE_RED,
  GRAY_BROWN
}

// 14.14
enum WeatherType {
  RAINBOW,
  SUNNY,
  PARTLY_CLOUDY,
  CLOUDY,
  WINDY,
  LIGHT_RAIN,
  RAIN,
  HEAVY_RAIN,
  THUNDERSTORM,
  SNOW,
  FOG,
  PENDING
}

// 14.15
enum CoverLevel { L1, L2, L3, L4, L5 }

// 14.16
enum CoverIntimacyTier { D1, D2, D3, D4, D5 }

// 14.17
enum CoverEmotionTier { E1, E2, E3, E4 }

// 14.18
enum MessageType {
  TEXT('文本'),
  IMAGE('图片'),
  VOICE('语音'),
  VIDEO('视频'),
  STICKER('表情'),
  LINK('链接'),
  FILE('文件'),
  SYSTEM('系统消息'),
  LOCATION('位置'),
  RED_PACKET('红包'),
  TRANSFER('转账'),
  CALL('通话记录'),
  OTHER('其他');

  const MessageType(this.label);
  final String label;

  /// 日文件以成员名传输。未知类型归入 OTHER，使新类型不阻断解析。
  static MessageType parse(String? name) => enumByName(values, name) ?? OTHER;
}

// 14.19
enum EvaluationStatus { PENDING, RUNNING, SUCCESS, FAILED, STALE }

// 14.20
enum HighlightType { OVERALL, HIGH_INTIMACY, HIGH_EMOTION, FUN, HIGH_SCORE }

// 14.21
enum HighlightSource { AUTO, MANUAL }

// 14.22
enum SyncStatus {
  IDLE,
  SYNCING,
  CANCELLED,
  SUCCESS,
  PARTIAL_SUCCESS,
  FAILED,
  PENDING_CONFIG,
  AUTH_FAILED,
  CONFIG_TIMEOUT
}

// 14.23
enum PeriodType { WEEK, MONTH, YEAR }

// 14.24
enum TrendMetric {
  OVERALL_SCORE,
  INTIMACY_SCORE,
  EMOTION_SCORE,
  COMMUNICATION_BALANCE,
  MESSAGE_COUNT,
  CHAR_COUNT,
  ME_COUNT,
  TA_COUNT,
  ME_CHARS,
  TA_CHARS,
  SEGMENT_COUNT,
  LONGEST_SEGMENT,
  REPLY_GAP_MEDIAN,
}

// 14.25
enum TrendGranularity { WEEK, MONTH, YEAR }

// 14.26
enum Theme { PAPER_CALENDAR, STAR_MAP, COLOR_FIELD, FROSTED_GLASS }

// 14.27
enum FilterScope { PREFERENCE, GIFT, HIGHLIGHT }

// 14.28
enum WriteBackEntity {
  DAY_CARD_USER_DATA,
  HIGHLIGHT_MEMORY,
  PREFERENCE_ITEM,
  PREFERENCE_CATEGORY_CUSTOM,
  GIFT_ITEM,
  USER_PREFERENCE,
  ANNIVERSARY
}

// 14.29
enum GateStatus { LOCKED, UNLOCKED, THROTTLED }

// 14.30
enum AnniversaryRepeatUnit { NONE, WEEK, MONTH, YEAR }

// 14.31
enum TimelineEntryType { NOTE, ANNIVERSARY }

// 14.32
enum CalendarSystem {
  GREGORIAN('公历'),
  LUNAR('农历');

  const CalendarSystem(this.label);
  final String label;
  static CalendarSystem? fromLabel(String label) =>
      _byLabel(values, (v) => v.label, label);
}
