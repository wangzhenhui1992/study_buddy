/// Shared primitives aligned with `content-spec/schemas/common.schema.json`.
enum CompanionExpression {
  idle('idle'),
  curious('curious'),
  happy('happy'),
  thinking('thinking'),
  celebrate('celebrate'),
  encourage('encourage'),
  restStretch('rest_stretch');

  const CompanionExpression(this.wireValue);

  final String wireValue;

  static CompanionExpression fromWire(String raw) {
    for (final value in CompanionExpression.values) {
      if (value.wireValue == raw) {
        return value;
      }
    }
    throw FormatException('Unknown CompanionExpression: "$raw"');
  }
}

class PinyinHint {
  const PinyinHint({
    required this.char,
    required this.pinyin,
  });

  final String char;
  final String pinyin;

  factory PinyinHint.fromJson(Map<String, dynamic> json) {
    return PinyinHint(
      char: readRequiredString(json, 'char'),
      pinyin: readRequiredString(json, 'pinyin'),
    );
  }
}

class VoiceScript {
  const VoiceScript({
    required this.text,
    required this.locale,
    this.speed = 'normal',
    this.audioPath,
    this.audioStatus = 'tts_only',
    this.pinyinHints = const <PinyinHint>[],
  });

  final String text;
  final String locale;
  final String speed;
  final String? audioPath;
  final String audioStatus;
  final List<PinyinHint> pinyinHints;

  bool get hasReadyAudio =>
      audioStatus == 'ready' && audioPath != null && audioPath!.isNotEmpty;

  factory VoiceScript.fromJson(Map<String, dynamic> json) {
    return VoiceScript(
      text: readRequiredString(json, 'text'),
      locale: readRequiredString(json, 'locale'),
      speed: readOptionalString(json, 'speed') ?? 'normal',
      audioPath: readOptionalString(json, 'audio_path'),
      audioStatus: readOptionalString(json, 'audio_status') ?? 'tts_only',
      pinyinHints: List<PinyinHint>.unmodifiable(
        readOptionalMapList(json, 'pinyin_hints').map(PinyinHint.fromJson),
      ),
    );
  }
}

class MediaRef {
  const MediaRef({
    required this.path,
    required this.altText,
    required this.status,
    this.generationPrompt,
  });

  final String path;
  final String altText;
  final String status;
  final String? generationPrompt;

  bool get isReady => status == 'ready';

  factory MediaRef.fromJson(Map<String, dynamic> json) {
    return MediaRef(
      path: readRequiredString(json, 'path'),
      altText: readRequiredString(json, 'alt_text'),
      status: readRequiredString(json, 'status'),
      generationPrompt: readOptionalString(json, 'generation_prompt'),
    );
  }
}

Map<String, dynamic> readRequiredMap(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  throw FormatException('Expected object for key "$key"');
}

Map<String, dynamic>? readOptionalMap(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  throw FormatException('Expected object or null for key "$key"');
}

String readRequiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String) {
    return value;
  }
  throw FormatException('Expected string for key "$key"');
}

String? readOptionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Expected string or null for key "$key"');
}

int readRequiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  if (value is num && value == value.toInt()) {
    return value.toInt();
  }
  throw FormatException('Expected integer for key "$key"');
}

int? readOptionalInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num && value == value.toInt()) {
    return value.toInt();
  }
  throw FormatException('Expected integer or null for key "$key"');
}

double readRequiredDouble(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is num) {
    return value.toDouble();
  }
  throw FormatException('Expected number for key "$key"');
}

double? readOptionalDouble(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  throw FormatException('Expected number or null for key "$key"');
}

bool readRequiredBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected bool for key "$key"');
}

bool? readOptionalBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected bool or null for key "$key"');
}

List<String> readRequiredStringList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! List) {
    throw FormatException('Expected string list for key "$key"');
  }
  return List<String>.unmodifiable(
    value.map((item) {
      if (item is String) {
        return item;
      }
      throw FormatException('Expected string item in "$key"');
    }),
  );
}

List<String> readOptionalStringList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return const <String>[];
  }
  if (value is! List) {
    throw FormatException('Expected string list or null for key "$key"');
  }
  return List<String>.unmodifiable(
    value.map((item) {
      if (item is String) {
        return item;
      }
      throw FormatException('Expected string item in "$key"');
    }),
  );
}

List<int> readRequiredIntList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! List) {
    throw FormatException('Expected int list for key "$key"');
  }
  return List<int>.unmodifiable(
    value.map((item) {
      if (item is int) {
        return item;
      }
      if (item is num && item == item.toInt()) {
        return item.toInt();
      }
      throw FormatException('Expected int item in "$key"');
    }),
  );
}

List<int> readOptionalIntList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return const <int>[];
  }
  if (value is! List) {
    throw FormatException('Expected int list or null for key "$key"');
  }
  return List<int>.unmodifiable(
    value.map((item) {
      if (item is int) {
        return item;
      }
      if (item is num && item == item.toInt()) {
        return item.toInt();
      }
      throw FormatException('Expected int item in "$key"');
    }),
  );
}

List<Map<String, dynamic>> readRequiredMapList(
  Map<String, dynamic> json,
  String key,
) {
  final value = json[key];
  if (value is! List) {
    throw FormatException('Expected object list for key "$key"');
  }
  return List<Map<String, dynamic>>.unmodifiable(
    value.map((item) {
      if (item is Map<String, dynamic>) {
        return item;
      }
      if (item is Map) {
        return Map<String, dynamic>.from(item);
      }
      throw FormatException('Expected object item in "$key"');
    }),
  );
}

List<Map<String, dynamic>> readOptionalMapList(
  Map<String, dynamic> json,
  String key,
) {
  final value = json[key];
  if (value == null) {
    return const <Map<String, dynamic>>[];
  }
  if (value is! List) {
    throw FormatException('Expected object list or null for key "$key"');
  }
  return List<Map<String, dynamic>>.unmodifiable(
    value.map((item) {
      if (item is Map<String, dynamic>) {
        return item;
      }
      if (item is Map) {
        return Map<String, dynamic>.from(item);
      }
      throw FormatException('Expected object item in "$key"');
    }),
  );
}
