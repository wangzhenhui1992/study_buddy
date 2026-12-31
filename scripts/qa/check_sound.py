"""Decode the offline mix from beginning to end. Requires FFmpeg and ffprobe."""
import array
from hashlib import sha256
import json
import math
from pathlib import Path
import re
from subprocess import PIPE, run
import sys

DIRECTORY = Path(__file__).resolve().parents[2] / 'app' / 'assets' / 'sound'
EVENTS = {'tap', 'correct', 'gentle_retry', 'hint', 'stage_advance', 'beam_hit', 'victory'}


def check(path):
    song = path.stem == 'map'
    size = path.stat().st_size
    assert 0 < size <= (2 * 1024 * 1024 if song else 50 * 1024), path
    probe = run(['ffprobe', '-v', 'error', '-show_streams', '-of', 'json', path],
                stdout=PIPE, check=True)
    track, = json.loads(probe.stdout)['streams']
    assert track['codec_name'] == 'mp3' and track['sample_rate'] == '48000'
    assert track['channels'] == 2, path
    result = run(['ffmpeg', '-nostdin', '-xerror', '-hide_banner', '-nostats',
                  '-i', path, '-af', 'ebur128=peak=true:framelog=verbose',
                  '-f', 'f32le', '-'], stdout=PIPE, stderr=PIPE, check=True)
    samples = array.array('f')
    samples.frombytes(result.stdout)
    if sys.byteorder != 'little':
        samples.byteswap()
    seconds = len(samples) / 96000
    assert 47.98 <= seconds <= 48.02 if song else .08 <= seconds <= 2, path
    assert max(map(abs, samples[:2] + samples[-2:])) < .025, path
    assert .04 < max(map(abs, samples)) < .99, path
    log = result.stderr.decode()
    peak = float(re.search(r'Peak:\s+([-\d.]+) dBFS', log).group(1))
    assert -18 <= peak < -1, path
    if song:
        level = float(re.search(r'I:\s+([-\d.]+) LUFS', log).group(1))
        assert -17.0 <= level <= -15.0
        # One-second windows include the natural breath between phrases.
        for offset in range(0, len(samples) - 95999, 96000):
            assert max(map(abs, samples[offset:offset + 96000])) > .005
        meter = f'{level:.1f} LUFS'
    else:
        rms = 10 * math.log10(sum(x * x for x in samples) / len(samples))
        assert -33 < rms < -14, path
        meter = f'{rms:.1f} dBFS RMS'
    print(f'{path.name:24} {seconds:6.3f}s {meter:16} {peak:5.1f} dBTP {size:8} bytes '
          f'{sha256(path.read_bytes()).hexdigest()}')


if __name__ == '__main__':
    names = {'map.mp3'} | {'sfx_' + event + '.mp3' for event in EVENTS}
    assert {path.name for path in DIRECTORY.iterdir()} == names
    for name in sorted(names):
        check(DIRECTORY / name)
    print('PASS 1 map loop + 7 local effects')
