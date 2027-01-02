/// Lower ranks win. Only Mandarin and known English variants are eligible.
/// The caller must independently check that the voice is installed and local.
int? speechLocaleRank(String actual, String expected) {
  final locale = actual.replaceAll('_', '-').toLowerCase();
  if (locale == expected.toLowerCase()) return 0;
  if (expected == 'zh-CN') {
    if (const {'zh-hans-cn', 'cmn-cn', 'cmn-hans-cn'}.contains(locale)) {
      return 1;
    }
    if (const {'zh', 'zh-hans', 'cmn', 'cmn-hans'}.contains(locale)) return 2;
    if (const {'zh-sg', 'zh-hans-sg', 'cmn-sg'}.contains(locale)) return 3;
  }
  if (expected == 'en-US') {
    if (locale == 'en') return 1;
    if (const {
      'en-gb',
      'en-au',
      'en-ca',
      'en-nz',
      'en-ie',
      'en-in',
    }.contains(locale)) {
      return 2;
    }
  }
  return null;
}
