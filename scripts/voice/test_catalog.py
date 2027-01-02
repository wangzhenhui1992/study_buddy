import unittest

from catalog import Script, collect, source_lines
from pronounce import prepare, number
from render import english_only, short_english


class ReadingScripts(unittest.TestCase):
    def test_number_groups_and_special_notation(self):
        for value, speech in [
            ('0', '零'), ('10', '十'), ('13', '十三'), ('101', '一百零一'),
            ('410010', '四十一万零一十'), ('8700003', '八百七十万零三'),
            ('1200000000', '十二亿'), ('207000020', '二亿零七百万零二十'),
            ('1010', '一千零一十'), ('0602', '零六零二'),
        ]:
            self.assertEqual(number(value), speech)
        for script, phrase in [
            ('算8＋3×7，先算哪一部分？', '算八加三乘七'),
            ('9－4＝5', '九减四等于五'), ('2/5小于4/5', '五分之二小于五分之四'),
            ('2024年10月', '二零二四年十月'), ('0.90米', '零点九零米'),
            ('11÷4＝2……3。', '十一除以四等于二余三'),
            ('9:30', '九点三十分'), ('8:00', '八点整'),
            ('记作＋8。借出6本记作－6。', '记作正八.借出六本记作负六.'),
            ('－0.5比＋1低', '负零点五比正一低'),
            ('（5－3）＋7', '左括号五减三右括号加七'),
            ('□－3', '方框减三'),
            ('3×（6＋8）', '三乘左括号六加八右括号'),
            ('先选___。', '先选空格'), ('□＜3', '方框小于三'),
        ]:
            self.assertIn(phrase, prepare(script), script)

    def test_phonics_and_english(self):
        self.assertTrue(english_only(prepare('Good morning!')))
        self.assertTrue(english_only(prepare('A cat.')))
        self.assertFalse(english_only(prepare('3＋4＝7，7－2＝5。')))
        self.assertFalse(english_only(prepare('读到 Good morning! 这是在说什么？')))
        self.assertFalse(english_only(prepare('/æ/')))
        self.assertEqual(prepare('Ms Lin and Mr Wu.'), 'Miz Lin and Mister Wu.')
        self.assertEqual(prepare('Ms. Li'), 'Miz Li')
        self.assertTrue(short_english(prepare('Ears.')))
        self.assertTrue(short_english(prepare('A cat.')))
        self.assertFalse(short_english(prepare('I like apples.')))
        self.assertFalse(short_english(prepare('英语小岛')))
        self.assertIn('blue book', prepare('看 a blue book。'))
        self.assertIn('two books', prepare('2 books, 9 yuan each.'))
        self.assertIn('eighteenth', prepare('June 18th.'))
        self.assertEqual('soup', prepare('soup'))
        self.assertIn('母', prepare('mǔ 的声母。'))
        self.assertIn('爱', prepare('没有声母的 ài。'))
        self.assertIn('六加三', prepare('6 + 3'))
        self.assertIn('山', prepare('读 shān。'))
        self.assertIn('飞,调号在婀上', prepare('“飞”的拼音fēi，调号在e上。'))
        self.assertIn('噢,婀', prepare('没有a再看o、e。声调标在韵母上。'))
        self.assertIn('C H', prepare('查“船”chuán，音序应写成 CH。'))
        self.assertIn('help', prepare('带有 help 音节的卡。'))
        self.assertIn('星光', prepare('“星光”'))
        with self.assertRaises(ValueError):
            prepare('  ')

    def test_words_in_context(self):
        for original, reading in [
            ('量教室的长，可以用米作单位。', '粮教室的常,可以用米作单位.'),
            ('甲柜底板长8格、宽2格。', '甲柜底板常八格,宽二格.'),
            ('长和宽，边长和周长', '常和宽,边常和周长'),
            ('一行白鹭上青天', '一航白鹭上青天'),
            ('先列后行，每行4个。', '先列后航,每航四个.'),
            ('6往后数2下，得8。', '六往后鼠二下,德八.'),
            ('先数一数，数出每盒只数。', '先鼠一鼠,鼠出每盒知数.'),
            ('两只小鸟，每只只讲一次。', '两知小鸟,每知只讲一次.'),
            ('两地的距离', '两帝的距离'),
            ('明月何时照我还', '明月何时照我环'),
        ]:
            self.assertEqual(reading, prepare(original))
        for original in ('投影长度', '长方形', '成长', '长出新叶', '船长',
                         '家长', '长大', '长高了', '行走', '按行为分类',
                         '按行进方向', '多行', '银行', '流量的变化', '工作量的变化',
                         '适量取餐', '每个数量的单位', '单价乘数量得到总价',
                         '准备还书', '还剩几本', '总数', '要数词作答', '读得一样',
                         '轻轻地走', '只要', '只有', '一到二只有一格',
                         '中间零只读一个零', '二百二十五只符合五的要求'):
            self.assertEqual(original, prepare(original))

    def test_bank_is_bound_to_actual_script(self):
        self.assertEqual(Script(' 你好 '), Script('你好'))
        self.assertNotEqual(Script('你').key, Script('好').key)
        self.assertNotEqual(Script('A', 'en-US').key, Script('A').key)
        self.assertNotEqual(Script('A').key, Script('A', speed='slow').key)
        with self.assertRaises(ValueError):
            Script(' ')

    def test_complete_published_library(self):
        data = list(source_lines())
        self.assertEqual(len(data), 27329 + 44)
        catalog = collect()
        self.assertTrue(set(data).issubset(catalog))
        self.assertIn(Script('算8＋3×7，先算哪一部分？'), catalog)
        self.assertIn(Script('Good morning!', 'en-US', 'slow'), catalog)
        self.assertIn(Script('我们用手指扮小狐狸，一起在桥上跳一跳！', speed='slow'), catalog)
        for script in catalog:
            line = prepare(script.text)
            self.assertTrue(line.strip(), script)
            self.assertNotRegex(line, r'[^a-zA-Z\u3400-\u9fff !?,.\':]', script)


if __name__ == '__main__':
    unittest.main()
