import io
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from bank import (ENTRY, HEADER, MAX_CLIP, build_index, digest, read_index,
                  recordings, requests, write_bank)
from catalog import Script


class SpokenBankTest(unittest.TestCase):
    def setUp(self):
        self.folder = TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.out = Path(self.folder.name)
        slow = Script('七加三', speed='slow')
        normal = Script(' 七加三 ')
        other = Script('不同')
        self.expected = requests({normal: normal, slow: normal, other: other})
        self.samples = [(key, b'OggS' + bytes(24) + b'OpusHead' + key.encode())
                        for key in self.expected]

    def test_index_layout_deduplication_and_aliases(self):
        write_bank(self.out, self.expected, self.samples)
        data = (self.out / 'index.bin').read_bytes()
        self.assertEqual(data[:8], b'SBV1\x03\0\0\0')
        self.assertEqual(len(data), 40 + 3 * 60)
        index = read_index(data)
        self.assertEqual(len(index), 3)
        self.assertEqual(len(set(index.values())), 2)
        self.assertEqual(sorted(index), list(index))
        self.assertEqual(list(recordings(self.out, self.expected)), self.samples)
        self.assertNotIn(Script('七加三', 'zh-en').key, index)

    def test_index_rejects_tampering_unordered_keys_and_oversize(self):
        names = [digest(b'a'), digest(b'b')]
        entry = (1, 0, 110, b'x' * 16)
        valid = build_index(dict.fromkeys(names, entry))
        for damaged in [valid[:-1], valid + b'a', valid[:-1] + b'\0',
                        build_index({names[0]: (1, 0, MAX_CLIP + 1, entry[3])})]:
            with self.assertRaises(ValueError):
                read_index(damaged)
        body = valid[-ENTRY.size:] + valid[HEADER.size:-ENTRY.size]
        with self.assertRaises(ValueError):
            read_index(HEADER.pack(b'SBV1', 2, digest(body)) + body)

    def test_corrupt_missing_trailing_or_wrong_recording_is_rejected(self):
        write_bank(self.out, self.expected, self.samples)
        path = self.out / (self.samples[0][0][:2] + '.bin')
        good = path.read_bytes()
        for bad in (good + b'\x01', good[:-1], good[:-1] + b'\0', b''):
            path.write_bytes(bad)
            with self.assertRaises(ValueError):
                list(recordings(self.out, self.expected))
        path.unlink()
        with self.assertRaises(ValueError):
            list(recordings(self.out, self.expected))
        with self.assertRaises(ValueError):
            write_bank(self.out / 'wrong', self.expected, reversed(self.samples))
        with self.assertRaises(ValueError):
            write_bank(self.out / 'missing', self.expected, self.samples[:-1])

    def test_degenerate_audio_fails_decode_if_audio_tools_installed(self):
        try:
            import av
            import numpy  # noqa: F401
        except ImportError:
            self.skipTest('Optional audio authoring tools')
        from bank import measure
        import wave
        out = io.BytesIO()
        with wave.open(out, 'wb') as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(16000)
            file.writeframes(bytes(32000))
        with self.assertRaises(ValueError):
            measure(('not-opus', out.getvalue()))
        with self.assertRaises(av.error.FFmpegError):
            measure(self.samples[0])

    def test_parent_samples_match_ogg_end_position_if_audio_tools_installed(self):
        try:
            import av  # noqa: F401
            import numpy  # noqa: F401
        except ImportError:
            self.skipTest('Optional audio authoring tools')
        from bank import ASSETS, measure
        import struct
        folder = ASSETS / 'voice'
        index = read_index((folder / 'index.bin').read_bytes())
        for phrase in [Script('你好！我们一起读故事吧。', speed='slow'),
                       Script('Hello! Let us read a story together.', 'en-US', 'slow')]:
            part, offset, length, expected = index[phrase.key]
            clip = (folder / f'{part:02x}.bin').read_bytes()[offset:offset + length]
            self.assertEqual(digest(clip)[:16], expected)
            skip = struct.unpack_from('<H', clip, clip.index(b'OpusHead') + 10)[0]
            end = struct.unpack_from('<q', clip, clip.rindex(b'OggS') + 6)[0]
            seconds, level = measure((phrase.text, clip))
            self.assertEqual(seconds, (end - skip) / 48000)
            self.assertTrue(-35 < level < -9)


if __name__ == '__main__':
    unittest.main()
