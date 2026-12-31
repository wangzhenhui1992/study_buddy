"""Regenerate the reviewed reading aid with pypinyin 0.55.0, offline."""
import json
from pathlib import Path
import re
import sys

from pypinyin import Style, lazy_pinyin, load_phrases_dict

# The speech layer retains the original text. The small reading guide uses
# written tones for 一 and 不, and a light medial syllable in reduplication.
pronunciations = {
    "树干": "shù gàn", "右转": "yòu zhuǎn", "左转": "zuǒ zhuǎn",
    "转弯": "zhuǎn wān", "转动": "zhuàn dòng", "转圈": "zhuàn quān",
    "粘着": "zhān zhe", "眼睛": "yǎn jing", "耳朵": "ěr duo",
    "狐狸": "hú li", "尾巴": "wěi ba", "灯笼": "dēng long",
    "长大": "zhǎng dà", "长高": "zhǎng gāo", "长出": "zhǎng chū",
    "长着": "zhǎng zhe", "长短": "cháng duǎn", "长长的": "cháng cháng de",
    "长方体": "cháng fāng tǐ", "长方形": "cháng fāng xíng",
    "数量": "shù liàng", "一行": "yī háng", "两行": "liǎng háng",
    "每行": "měi háng", "几行": "jǐ háng", "银行": "yín háng",
    "音乐": "yīn yuè", "乐器": "yuè qì", "快乐": "kuài lè",
    "还剩": "hái shèng", "还有": "hái yǒu", "还要": "hái yào",
    "归还": "guī huán", "还给": "huán gěi", "需要": "xū yào",
    "数出": "shǔ chū", "数一数": "shǔ yi shǔ", "数数": "shǔ shù",
    "数到": "shǔ dào", "数了": "shǔ le", "数完": "shǔ wán",
    "算一算": "suàn yi suàn", "量一量": "liáng yi liáng",
    "想一想": "xiǎng yi xiǎng", "读一读": "dú yi dú", "看一看": "kàn yi kàn",
    "试一试": "shì yi shì", "分一分": "fēn yi fēn", "比一比": "bǐ yi bǐ",
    "说一说": "shuō yi shuō", "找一找": "zhǎo yi zhǎo",
    "哪个": "nǎ ge", "几个": "jǐ ge", "什么": "shén me", "怎么": "zěn me",
    "孩子": "hái zi", "时候": "shí hou", "故事": "gù shi", "朋友": "péng you",
    "风车": "fēng chē", "谷仓": "gǔ cāng", "学伴": "xué bàn",
    "橡果": "xiàng guǒ", "米粒": "mǐ lì", "松果": "sōng guǒ",
    "干垃圾": "gān lā jī", "用处": "yòng chu", "空着": "kòng zhe",
    "收拾": "shōu shi", "还没": "hái méi", "还不够": "hái bù gòu",
    "好朋友": "hǎo péng you", "地方": "dì fang", "东西": "dōng xi",
    "铺好": "pū hǎo", "铺开": "pū kāi", "迎着": "yíng zhe",
    "一场影戏": "yī chǎng yǐng xì",
    "往大数": "wǎng dà shǔ", "扎一捆": "zā yī kǔn", "扎到": "zā dào",
    "散的": "sǎn de", "配一配": "pèi yi pèi", "规矩": "guī ju",
    "照片": "zhào piàn", "礼貌地": "lǐ mào de", "平静地": "píng jìng de",
    "长得像": "zhǎng de xiàng", "飞得像": "fēi de xiàng",
    "长和短": "cháng hé duǎn", "长在": "zhǎng zài",
    "长的": "cháng de", "一样长": "yī yàng cháng", "短到长": "duǎn dào cháng",
    "拃长": "zhǎ cháng", "多长": "duō cháng", "它长": "tā cháng",
    "间长": "jiān cháng", "长几": "cháng jǐ", "长四": "cháng sì", "长五": "cháng wǔ",
    "在转": "zài zhuàn", "会转": "huì zhuàn", "转起来": "zhuàn qǐ lái",
    "转了个圈": "zhuàn le ge quān", "转了半圈": "zhuàn le bàn quān",
    "转过半圈": "zhuàn guò bàn quān", "转一圈": "zhuàn yī quān",
    "转一转": "zhuàn yi zhuàn", "针转到": "zhēn zhuàn dào",
    "这行": "zhè háng", "整行": "zhěng háng", "三行": "sān háng",
    "和为": "hé wéi", "加一得": "jiā yī dé", "减一得": "jiǎn yī dé",
    "数中间": "shǔ zhōng jiān", "量桌": "liáng zhuō",
    "自己的": "zì jǐ de", "爸爸": "bà ba", "妈妈": "mā ma",
    "哥哥": "gē ge", "姐姐": "jiě jie", "妹妹": "mèi mei", "弟弟": "dì di",
}

rules = Path(__file__).resolve().parents[2] / "content/extensions/reading-rules.json"
pronunciations.update(json.loads(rules.read_text(encoding="utf-8")))
for phrase, tones in pronunciations.items():
    assert len(phrase) == len(tones.split()), phrase
load_phrases_dict({key: [[s] for s in value.split()] for key, value in pronunciations.items()})

# Keep the reading guide independent of the segmenter's word boundaries.
# Use specific phrases to distinguish a verb (长得像) from a length (短到长).
phrases = re.compile("(?=(" + "|".join(map(re.escape,
                     sorted(pronunciations, key=len, reverse=True))) + "))")
token = re.compile(
    r"[\u3400-\u9fff]+|[a-zA-ZÀ-ÖØ-öø-žǍ-ǜüÜ]+(?:[.’'][a-zA-Z]+)*"
    r"|[0-9]+(?:\.[0-9]+)?|……|[+\-−×÷＝=<>＋－（）]"
)


def read(text):
    # Avoid splitting English words, numerals and written pinyin into letters.
    words = []
    for item in token.finditer(text):
        part = item.group()
        if not re.match(r"[\u3400-\u9fff]", part):
            words.append(part)
            continue
        tones = lazy_pinyin(part, style=Style.TONE, strict=True)
        assert len(tones) == len(part), part
        for i, char in enumerate(part):
            if char == "一":
                tones[i] = "yī"
            elif char == "不":
                tones[i] = "bù"
            elif char == "的":
                tones[i] = "de"
            elif char == "只" and re.search(r"[0-9一二两三四五六七八九十几每]\s*$", text[:item.start() + i]):
                tones[i] = "zhī"
            elif char == "长" and re.match(r"\d", text[item.start() + i + 1:]):
                tones[i] = "cháng"
            elif char == "行" and re.search(r"\d\s*$", text[:item.start() + i]):
                tones[i] = "háng"
        # Phrases can overlap, e.g. 量教室 + 教室的长. Keep each correction
        # outside the shared characters and let the more specific phrase win.
        for match in sorted(phrases.finditer(part), key=lambda m: len(m.group(1))):
            tones[match.start(1):match.end(1)] = pronunciations[match.group(1)].split()
        words.extend(tones)
    return " ".join(words)


if __name__ == "__main__":
    if len(sys.argv) not in (1, 3):
        raise SystemExit("pinyin.py [phrases.json readings.json]")
    files = len(sys.argv) == 3
    source = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8")) if files else json.load(sys.stdin)
    result = json.dumps({text: read(text) for text in source}, ensure_ascii=False, indent=2)
    if files:
        Path(sys.argv[2]).write_text(result, encoding="utf-8")
    else:
        print(result)
