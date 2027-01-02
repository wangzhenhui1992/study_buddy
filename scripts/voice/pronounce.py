"""Prepare speech only. Display strings and exercises are never rewritten."""

import re

_DIGITS = '零一二三四五六七八九'
_EN = ('zero one two three four five six seven eight nine ten eleven twelve '
       'thirteen fourteen fifteen sixteen seventeen eighteen nineteen').split()
_ORDINAL = ('zero first second third fourth fifth sixth seventh eighth ninth tenth '
            'eleventh twelfth thirteenth fourteenth fifteenth sixteenth seventeenth '
            'eighteenth nineteenth twentieth').split()


def digit_names(raw):
    return ''.join(_DIGITS[int(n)] for n in raw)


def number(raw):
    """Chinese integer pronunciation by four-digit groups, retaining leading zeros."""
    if raw.startswith('0') or len(raw) > 12:
        return digit_names(raw)
    parts = []
    zero = False
    for pos in range((len(raw) - 1) // 4, -1, -1):
        block = raw[max(0, len(raw) - (pos + 1) * 4):len(raw) - pos * 4]
        if int(block) == 0:
            zero = True
            continue
        for i, digit in enumerate(block):
            unit = len(block) - i - 1
            if digit == '0':
                zero = True
                continue
            if zero and parts and parts[-1] != '零':
                parts.append('零')
            zero = False
            if not (digit == '1' and unit == 1 and not parts):
                parts.append(_DIGITS[int(digit)])
            if unit:
                parts.append('个十百千'[unit])
        if pos:
            parts.append('个万亿'[pos])
        zero = False
    return ''.join(parts)


def english(value):
    if value < 20:
        return _EN[value]
    if value < 100:
        tens = ('', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy',
                'eighty', 'ninety')[value // 10]
        return tens + (' ' + _EN[value % 10] if value % 10 else '')
    return ' '.join(_EN[int(d)] for d in str(value))


def _ordinal(m):
    value = int(m[1])
    if m[0] == '11st':  # Keep the intended spelling error in a true/false prompt.
        return 'eleven S T'
    if value < len(_ORDINAL):
        return _ORDINAL[value]
    return english(value // 10 * 10) + ' ' + _ORDINAL[value % 10]


def _time(m):
    return number(m[1]) + '点' + ('整' if int(m[2]) == 0 else number(m[2]) + '分')


# Use homophones for the syllables being demonstrated, not English spellings.
_PINYIN = dict(t.split(':') for t in (
    'biàn:变 bà:爸 bá:拔 bái:白 bù:布 bā:八 bēi:杯 chuán:船 chán:蝉 cháng:常 '
    'cháo:潮 chén:晨 chóng:虫 chú:除 chǔ:楚 cóng:从 dà:大 dàn:蛋 dá:达 '
    'dēng:灯 dǎ:打 dǎo:岛 fà:珐 fā:发 fēi:飞 huán:环 hào:号 hái:孩 háng:航 '
    'háo:毫 hǎi:海 hǎo:好 jià:价 jiàng:匠 jiāo:交 jiǎ:甲 jué:决 jì:记 kǒu:口 '
    'liú:流 làng:浪 lè:乐 lóng:龙 lù:路 lú:炉 lǐ:里 mà:骂 mó:磨 mù:木 mú:氁 '
    'mǎ:马 mǎn:满 mǔ:母 pián:骈 piāo:飘 qiáng:墙 qiǎng:抢 qíng:晴 qīng:轻 '
    'qǐng:请 rì:日 rú:如 shuǐ:水 shì:是 shā:沙 shān:山 shū:书 shǔ:鼠 sàn:散 '
    'sì:四 sā:撒 sū:苏 sǎn:伞 tuī:推 tán:谈 tǎ:塔 wēng:翁 xià:下 xiān:先 '
    'xiǎn:显 xíng:形 xīn:心 yuè:月 yà:亚 yàng:样 zhòng:众 zhāo:招 zhī:知 '
    'zhǎng:掌 zài:在 zǎi:仔 ài:爱 à:吖 á:嗄 ā:阿 ǎ:锕'
).split())
_PINYIN_CONTEXT = re.compile(
    r'拼音|平舌|翘舌|舌尖|韵母|声母|鼻音|鼻韵|音节|音序|声调|调号|[āáǎàēéěèīíǐìōóǒòūúǔù]'
    r'|(?<![A-Za-z])(?:zh|sh|iu|ui|ao|ou)(?![A-Za-z])|i 和 u')
_INITIALS = dict(t.split(':') for t in (
    'zh:知 ch:吃 sh:诗 z:资 c:雌 s:丝 n:呢 ng:嗯 eng:鞥 ing:英 ang:肮 '
    'an:安 en:恩 ong:翁 in:阴 deng:灯 tui:推 u:乌 a:阿 ai:挨 ao:凹 '
    'iu:优 ui:威 i:衣 ou:欧 o:噢 e:婀 ei:诶 bai:掰 ta:它 de:的 '
    'b:波 p:坡 m:摸 f:佛 d:得 t:特 l:肋 g:哥 k:科 h:喝 j:鸡 q:七 x:西 r:日'
).split())
_WORD = re.compile(r'[A-Za-zāáǎàēéěèīíǐìōóǒòūúǔù]+')
_SYMBOLS = str.maketrans({'×': '乘', '÷': '除以', '＝': '等于', '＋': '加',
    '－': '减', '+': '加', '＜': '小于', '＞': '大于', '□': '方框', '→': '然后',
    '〇': '零', '，': ',', '；': ',', '。': '.', '？': '?', '！': '!',
    '、': ',', '：': ',', '’': "'", '《': '', '》': '', '“': '', '”': '',
    '—': '', '…': ',', '　': ' '})


def _polyphones(s):
    """Pronunciation hints for the reviewed library, before stripping quotes.

    Only the synthesizer sees these spellings. Keep the original words for
    matching the on-screen script, e.g. 长 of a rectangle vs 长 of a captain.
    """
    # The model reads a stand-alone 长 as zhǎng, even after units and before
    # numbers. Keep words with known readings and examples about growing.
    s = s.replace('轮船长长', '轮船常常').replace('影长在', '影常在')
    s = s.replace('长绳的“长”', '常绳的“常”')
    s = s.replace('叶子长了', '叶子掌了').replace('树上长的', '树上掌的')
    s = s.replace('新长的笋', '新掌的笋')
    s = re.sub(r'(?<![生助快成增家船队校班年周])长'
               r'(?![大出辈高叶好在得什怎新度方江短处途颈久发线条]|”)', '常', s)
    s = re.sub(r'(?<![数质商总水音热雨用能份分重增余印书定等同作力适测流])量'
               r'(?=出|取|起|到|法|布|纸|高|角|桌|铅|教|两|剩|谁|面|身|什|变|一|得|[长常]|尺|的)',
               '粮', s)
    s = re.sub(r'(?<=[量粮]一)量|(?<=开始)量|(?<=[来勺右])量', '粮', s)
    s = s.replace('零刻度量，', '零刻度粮，')
    # Rows, columns and poetry vs actions, travel and speed.
    s = re.sub(r'(?<=[一二三四五六七八九十两几每整换这那跨逐少\d])行(?![驶走人车程])'
               r'|(?<=列后)行|(?<=列、)行|(?<=按)行(?=相加)|(?<=成)行|(?<=分)行(?=记)'
               r'|行(?=列|数|号|向上|从下|的格)', '航', s)
    s = s.replace('同行要让', '同航要让').replace('同列或同行', '同列或同航')
    s = s.replace('“行”怎么读', '“航”怎么读').replace('“行”表示', '“航”表示')
    # Distinguish the counting verb from the noun in “每盒只数” or “数词”.
    s = re.sub(r'(?<=[先再起着能])数(?![量字位词])|(?<=往[上下前后])数'
               r'|(?<=向[左右上下前后])数|(?<![的盒]只)(?<=只)数(?![，。])'
               r'|(?<=要)数(?![词字])|(?<=直接)数|(?<=地)数|数(?=几步|了几|小格|笔画|出)', '鼠', s)
    s = s.replace('鼠一数', '鼠一鼠').replace('数一鼠', '鼠一鼠')
    # Classifier zhī and adverb zhǐ, sometimes in the very same phrase.
    s = re.sub(r'(?<=[两二三四五六七八九十零这那每哪\d])只(?![有是需读要]|符合)'
               r'|(?<=\d )只(?!到)|(?<=[的盒])只(?=数)', '知', s)
    s = re.sub(r'(?<=[甲乙两扫拖菜占])地|(?<=出发)地', '帝', s)
    s = re.sub(r'得(?=[\d零一二三四五六七八九十])(?!一样)', '德', s)
    # A few phrases in which the quoted character has to match the example.
    for original, hint in (
        ('“还”读 huán', '“环”读 huán'), ('“还”在这里读 huán', '“环”在这里读 huán'),
        ('还书的还读', '还书的环读'), ('明月何时照我还', '明月何时照我环'),
        ('乐曲的“乐”', '乐曲的“月”'), ('鲜为人知的“鲜”', '鲜为人知的“显”'),
        ('鲜为人知的鲜', '鲜为人知的显'), ('处暑', '楚暑'), ('处理', '楚理'),
        ('记载和一年半载里的载读', '记载和一年半载里的宰读'),
        ('朝阳里的朝', '朝阳里的招'), ('朝读 zhāo', '招读 zhāo'),
        ('重游', '虫游'), ('重写的意思', '虫写的意思'), ('数重山', '数虫山'),
        ('种下', '众下'), ('妈妈种花', '妈妈众花'), ('米粒种花', '米粒众花'),
        ('谁种了豆', '谁众了豆'),
    ):
        s = s.replace(original, hint)
    return s


def prepare(text):
    s = text.strip()
    if not s:
        raise ValueError('No words to read')
    s = _polyphones(s)
    if _PINYIN_CONTEXT.search(s):
        s = _WORD.sub(lambda m: _PINYIN.get(m[0], _INITIALS.get(m[0], m[0])), s)
        if '音序' in s:
            s = s.replace('CH', 'C H')
    if any(c in s for c in '龘靐齉'):
        raise ValueError('A reserved phonics marker occurs in the source')
    s = s.replace('/æ/', '龘').replace('/eɪ/', '靐').replace('/æt/', '齉')
    s = re.sub(r'\bPE\b', 'P E', s)
    # Dialogue names use a title, not two separately spelled letters.
    s = re.sub(r'(?<![A-Za-z])Ms\.?(?=\s+[A-Z])', 'Miz', s)
    s = re.sub(r'(?<![A-Za-z])Mr\.?(?=\s+[A-Z])', 'Mister', s)
    s = re.sub(r'(?<=\d)…+(?=\d)', '余', s)
    # Grade-five temperatures and signed distances use the same glyphs
    # as the two binary operators. Read the sign before digit expansion.
    s = re.sub(r'(?<![\d零一二三四五六七八九十百千万亿）□\s])([＋－])(?=\d)',
               lambda m: '负' if m[1] == '－' else '正', s)
    s = re.sub(r'[_＿]+', '空格', s)
    if re.search(r'（[0-9]', s):
        s = s.replace('（', '左括号').replace('）', '右括号')
    s = s.replace('（', ',').replace('）', ',')
    s = re.sub(r'(\d{1,2}):(\d{2})', _time, s)
    s = re.sub(r'(\d{1,2})(st|nd|rd|th)', _ordinal, s)
    s = re.sub(r'(\d+)F\b', lambda m: english(int(m[1])) + ' F', s)
    s = re.sub(r'(\d+)/(\d+)', lambda m: number(m[2]) + '分之' + number(m[1]), s)
    s = re.sub(r'(\d+)\.(\d+)', lambda m: number(m[1]) + '点' + digit_names(m[2]), s)
    s = re.sub(r'(?<!\d)(\d{4})(?=年)', lambda m: digit_names(m[1]), s)
    s = re.sub(r'(\d+)(?=\s*[A-Za-z])', lambda m: english(int(m[1])) + ' ', s)
    s = re.sub(r'(?<=[A-Za-z]) (\d+)', lambda m: ' ' + english(int(m[1])), s)
    s = re.sub(r'\d+', lambda m: number(m[0]), s).translate(_SYMBOLS)
    s = re.sub(r'(?<=[\u3400-\u9fff])\s+(?=[\u3400-\u9fff])', '', s)
    s = re.sub(r'\s+', ' ', s).strip()
    if not re.search(r'[a-zA-Z\u3400-\u9fff]', s):
        raise ValueError(f'Empty utterance for {text}')
    return s
