"""Read only the shipping, versioned course inputs. No personal data or backups."""

import hashlib
import json
import re
import sys
import zipfile
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "app/assets"
LIB = ROOT / "app/lib"


@dataclass(frozen=True, order=True)
class Script:
    text: str
    locale: str = 'zh-CN'
    speed: str = 'normal'

    def __post_init__(self):
        object.__setattr__(self, 'text', self.text.strip())
        if not self.text or self.locale not in ('zh-CN', 'zh-en', 'en-US'):
            raise ValueError(f'Invalid voice script: {self!r}')
        if self.speed not in ('normal', 'slow'):
            raise ValueError(f'Invalid speed: {self.speed}')

    @property
    def key(self):
        payload = '\n'.join((self.locale, self.speed, self.text))
        return hashlib.sha256(payload.encode()).digest()


def documents():
    for path in sorted((ASSETS / 'packs/sh-2026-g1s1-starter').rglob('*.json')):
        yield json.loads(path.read_bytes())
    for path in sorted((ASSETS / 'grade_library').glob('*.sbp')):
        with zipfile.ZipFile(path) as archive:
            for name in sorted(archive.namelist()):
                if name.endswith('.json'):
                    yield json.loads(archive.read(name))
    # The optional lantern-bridge lesson ships in both delivery ZIPs. Use the
    # same checked-in source as its authoring tool. The film and slideshow
    # have identical spoken text, so no MP4 or production tools are needed.
    sys.path.insert(0, str(ROOT / 'content/extensions/cinema'))
    try:
        from lesson import documents as lesson_documents
        companion = lesson_documents(ready=True, web=True)
    finally:
        sys.path.pop(0)
    yield from companion.values()


def objects(node):
    if isinstance(node, dict):
        yield node
        node = node.values()
    elif not isinstance(node, list):
        return
    for child in node:
        yield from objects(child)


def source_lines():
    for doc in documents():
        for data in objects(doc):
            if 'audio_status' in data and 'text' in data:
                yield Script(data['text'], data['locale'], data.get('speed', 'normal'))


def interface_text():
    """Static navigation cues plus finite variants from the built-in cast."""
    names = {'小伙伴'}
    for doc in documents():
        names.update(v['name'] for v in doc.get('companions', ()))
        for island in doc.get('islands', ()):
            yield '到啦！这里是' + island['title'] + '。'
        for data in objects(doc):
            for field in ('step_hint', 'kid_feedback', 'feedback_text'):
                if data.get(field):
                    yield data[field]

    for path in sorted(LIB.rglob('*.dart')):
        if path.name.endswith('.g.dart'):
            continue
        code = path.read_text(encoding='utf-8')
        yield from re.findall(
            r"VoiceScript\(\s*text:\s*'([^'$]+)'\s*,\s*locale:\s*'zh-CN'", code)
        if path.name == 'review_availability.dart':
            yield from re.findall(r"'([^'$\n]*[\u3400-\u9fff][^'$\n]*)'", code)
        if path.name == 'dungeon_capability_checker.dart':
            yield from re.findall(r"previewMessage:\s*'([^'$]+)'", code)
        if path.name == 'dungeon_unlock_evaluator.dart':
            for phrase in re.findall(r"reason:\s*'([^']+)'", code):
                if '$minStars' in phrase:
                    for count in (1, 2, 3):
                        yield phrase.replace('$minStars', str(count))
                elif '$' not in phrase:
                    yield phrase
        if path.name == 'island_map_screen.dart':
            yield from re.findall(r"message: [^\n]+\?\? '([^']+)'", code)
        if path.name == 'quest_availability.dart':
            for message in re.findall(r"'([^'\n]*[\u3400-\u9fff][^'\n]*)'", code):
                if '$' not in message:
                    yield message
                else:
                    for grade in range(1, 6):
                        yield message.replace(chr(36) + '{game.profile!.grade}', str(grade))
        if path.name == 'curriculum_metadata_style.dart':
            for domain in re.findall(r"\btitle: '([^']+)'", code):
                yield domain + '小岛正在搭建故事小屋，敬请期待更多离线内容包哦！'
        if path.name == 'question_evaluator.dart':
            yield from re.findall(r"static const String _default\w+Text =\s*'([^']+)';", code)
        if path.name == 'daily_completed_screen.dart':
            message = re.search(r"kGoodnightVoiceText =\s*'([^']+)';", code)[1]
            yield message
            for name in sorted(names):
                yield name + '说：' + message
        if path.name == 'pacing_guard_overlay.dart':
            for name in sorted(names):
                for minutes in range(10, 41, 5):
                    yield f'已经认真学习 {minutes} 分钟啦！快和{name}一起伸个懒腰，向远处看看绿色风景休息 20 秒吧！'
    yield '太棒啦！所有错题迷雾都已经全部清空，你可以回地图探险或来一组轻松热身！'
    yield '这关没有待练题，其他题可以去错题清雾站复习。'
    yield '迷雾已全部清空！你把错题都打败啦，真是太棒的小探险家！'


def collect():
    """Map lookup keys to recordings. Reuse the original hint for a retry."""
    items = {s: s for s in source_lines()}
    for sample in (Script('你好！我们一起读故事吧。', speed='slow'),
                   Script('Hello! Let us read a story together.', 'en-US', 'slow')):
        items[sample] = sample
    for text in interface_text():
        cue = Script(text, speed='slow')
        # Generated feedback sometimes repeats a hint at a different speed.
        # Reuse the whole recording, with a separate exact lookup for the cue.
        equivalent = Script(text)
        items.setdefault(cue, items.get(equivalent, cue))
    return items
