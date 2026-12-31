/// Match locale variants emitted by Android engines and browser speech APIs.
bool matchesSpeechLocale(String actual, String expected) {
  final locale = actual.replaceAll('_', '-').toLowerCase();
  return locale == expected.toLowerCase() ||
      (expected == 'zh-CN' &&
          const {'zh-hans-cn', 'cmn-cn', 'cmn-hans-cn'}.contains(locale));
}
